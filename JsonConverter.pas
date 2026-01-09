unit JsonConverter;

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  System.DateUtils, System.Rtti, System.TypInfo;

type
  {
    Class: TJsonConvertException
    Description: JSON转换异常类
  }
  TJsonConvertException = class(Exception)
  private
    FErrorCode: Integer;
  public
    constructor Create(const Msg: string; ErrorCode: Integer);
    property ErrorCode: Integer read FErrorCode;
  end;

  {
    Class: TConvertOptions
    Description: 转换选项
  }
  TConvertOptions = record
    CustomFormat: TFormatSettings;
    UseUtcTime: Boolean;
    SkipNullValues: Boolean;
    StrictMode: Boolean;  // 严格模式：True=遇到未知字段时报错，False=忽略未知字段
    procedure Init;
  end;

  {
    Class: TJsonRecordConverter
    Description: JSON与结构体转换器
    Thread Safety: 线程安全
  }
  TJsonRecordConverter = class(TObject)
  private
    class var
      FDefaultOptions: TConvertOptions;
    class constructor Create;

    { Forward declarations for helper functions }
    class function TValueToJsonValue(const Value: TValue; const Options: TConvertOptions; const Ctx: TRttiContext): TJSONValue;
    class procedure JsonValueToField(JsonValue: TJSONValue; Field: TRttiField; Rec: Pointer; const Options: TConvertOptions; const Ctx: TRttiContext);
    class procedure HandleNestedRecord(JsonObj: TJSONObject; Field: TRttiField; Rec: Pointer; const Options: TConvertOptions; const Ctx: TRttiContext);
    class function ParseRecordArray(JsonArray: TJSONArray; ArrayType: TRttiDynamicArrayType; const FieldName: string; const Options: TConvertOptions; const Ctx: TRttiContext): TValue;
    class function SerializeRecordArray(const ArrayValue: TValue; const ElementType: TRttiType; const Options: TConvertOptions; const Ctx: TRttiContext): TJSONArray;
    class procedure InitializeRecordFields(RecType: TRttiType; Rec: Pointer; const Options: TConvertOptions; const Ctx: TRttiContext);
    class procedure HandleUnknownFields(JsonObj: TJSONObject; RecType: TRttiType; const Options: TConvertOptions);

  public
    { 结构体转JSON }
    class function RecordToJson<T>(const Rec: T; const Options: TConvertOptions): string; overload;
    class function RecordToJson<T>(const Rec: T): string; overload;

    { JSON转结构体 }
    class function JsonToRecord<T>(const JsonStr: string; const Options: TConvertOptions): T; overload;
    class function JsonToRecord<T>(const JsonStr: string): T; overload;

    { 保存到文件 }
    class procedure RecordToJsonFile<T>(const Rec: T; const FilePath: string; const Options: TConvertOptions); overload;
    class procedure RecordToJsonFile<T>(const Rec: T; const FilePath: string); overload;

    { 从文件读取 }
    class function JsonFileToRecord<T>(const FilePath: string; const Options: TConvertOptions): T; overload;
    class function JsonFileToRecord<T>(const FilePath: string): T; overload;

    class property DefaultOptions: TConvertOptions read FDefaultOptions write FDefaultOptions;
  end;

implementation

{ TJsonConvertException }

constructor TJsonConvertException.Create(const Msg: string; ErrorCode: Integer);
begin
  inherited Create(Msg);
  FErrorCode := ErrorCode;
end;

{ TConvertOptions }

procedure TConvertOptions.Init;
begin
  // 使用系统默认格式设置
  CustomFormat := TFormatSettings.Create;

  // 设置日期时间格式
  CustomFormat.DateSeparator := '-';
  CustomFormat.TimeSeparator := ':';
  CustomFormat.ShortDateFormat := 'yyyy-mm-dd';
  CustomFormat.LongDateFormat := 'yyyy-mm-dd';
  CustomFormat.ShortTimeFormat := 'HH:nn:ss';
  CustomFormat.LongTimeFormat := 'HH:nn:ss';

  UseUtcTime := False;
  SkipNullValues := False;
  StrictMode := False;  // 默认非严格模式，支持向后兼容性
end;

{ TJsonRecordConverter }

class constructor TJsonRecordConverter.Create;
begin
  FDefaultOptions.Init;
end;

{ TValueToJsonValue }

class function TJsonRecordConverter.TValueToJsonValue(const Value: TValue; const Options: TConvertOptions; const Ctx: TRttiContext): TJSONValue;
var
  TypeInfo: PTypeInfo;
  RecordType: TRttiType;
  Field: TRttiField;
  FieldValue: TValue;
begin
  Result := nil;

  if Value.IsEmpty then
  begin
    Result := TJSONNull.Create;
    Exit;
  end;

  TypeInfo := Value.TypeInfo;

  case TypeInfo^.Kind of
    tkInteger, tkInt64:
      Result := TJSONNumber.Create(Value.AsInt64);

    tkEnumeration:
      begin
        if TypeInfo = System.TypeInfo(Boolean) then
          Result := TJSONBool.Create(Value.AsBoolean)
        else
          Result := TJSONNumber.Create(Value.AsOrdinal);
      end;

    tkFloat:
      begin
        // 根据具体类型进行差异化处理，确保往返一致性
        if TypeInfo = System.TypeInfo(TDate) then
        begin
          // TDate类型仅保留日期部分，使用自定义格式
          Result := TJSONString.Create(FormatDateTime('yyyy-mm-dd', Value.AsExtended, Options.CustomFormat));
        end
        else if TypeInfo = System.TypeInfo(TDateTime) then
        begin
          // TDateTime类型保留完整日期时间，使用自定义格式
          Result := TJSONString.Create(FormatDateTime('yyyy-mm-dd hh:nn:ss', Value.AsExtended, Options.CustomFormat));
        end
        else if TypeInfo = System.TypeInfo(TTime) then
        begin
          // TTime类型处理，使用自定义格式
          Result := TJSONString.Create(FormatDateTime('hh:nn:ss', Value.AsExtended, Options.CustomFormat));
        end
        else
          Result := TJSONNumber.Create(Value.AsExtended);
      end;

    tkUString, tkLString, tkWString, tkString:
      Result := TJSONString.Create(Value.AsString);

    tkSet:
      Result := TJSONString.Create(Value.ToString);

    tkDynArray:
      begin
        // 动态数组处理
        // 获取元素类型信息
        var ElementType := Ctx.GetType(Value.TypeInfo^.TypeData^.DynArrElType^);
        if ElementType <> nil then
        begin
          // 处理字符串数组
          if ElementType.TypeKind in [tkUString, tkLString, tkWString, tkString] then
          begin
            Result := TJSONArray.Create;
            var StrArray := Value.AsType<TArray<string>>;
            for var I := 0 to High(StrArray) do
              TJSONArray(Result).Add(StrArray[I]);
          end
          else
          begin
            // 处理其他类型的动态数组（包括记录数组）
            // 使用SerializeRecordArray处理记录数组
            Result := SerializeRecordArray(Value, ElementType, Options, Ctx);
            if Result = nil then
              raise TJsonConvertException.Create('不支持的动态数组类型: ' + string(Value.TypeInfo^.Name), 7002);
          end;
        end
        else
          raise TJsonConvertException.Create('不支持的动态数组类型: ' + string(Value.TypeInfo^.Name), 7002);
      end;

    tkRecord:
      begin
        // 直接处理嵌套结构体，避免递归调用
        Result := TJSONObject.Create;
        RecordType := Ctx.GetType(TypeInfo);
        for Field in RecordType.GetFields do
        begin
          FieldValue := Field.GetValue(Value.GetReferenceToRawData);
          if not FieldValue.IsEmpty then
          begin
            case FieldValue.TypeInfo^.Kind of
              tkInteger, tkInt64:
                TJSONObject(Result).AddPair(Field.Name, TJSONNumber.Create(FieldValue.AsInt64));
              tkEnumeration:
                begin
                  if FieldValue.TypeInfo = System.TypeInfo(Boolean) then
                    TJSONObject(Result).AddPair(Field.Name, TJSONBool.Create(FieldValue.AsBoolean))
                  else
                    TJSONObject(Result).AddPair(Field.Name, TJSONNumber.Create(FieldValue.AsOrdinal));
                end;
              tkFloat:
                begin
                  // 根据具体类型进行差异化处理，确保往返一致性
                  if FieldValue.TypeInfo = System.TypeInfo(TDate) then
                  begin
                    // TDate类型仅保留日期部分，使用自定义格式
                    TJSONObject(Result).AddPair(Field.Name, TJSONString.Create(FormatDateTime('yyyy-mm-dd', FieldValue.AsExtended, Options.CustomFormat)));
                  end
                  else if FieldValue.TypeInfo = System.TypeInfo(TDateTime) then
                  begin
                    // TDateTime类型保留完整日期时间，使用自定义格式
                    TJSONObject(Result).AddPair(Field.Name, TJSONString.Create(FormatDateTime('yyyy-mm-dd hh:nn:ss', FieldValue.AsExtended, Options.CustomFormat)));
                  end
                  else if FieldValue.TypeInfo = System.TypeInfo(TTime) then
                  begin
                    // TTime类型处理，使用自定义格式
                    TJSONObject(Result).AddPair(Field.Name, TJSONString.Create(FormatDateTime('hh:nn:ss', FieldValue.AsExtended, Options.CustomFormat)));
                  end
                  else
                    TJSONObject(Result).AddPair(Field.Name, TJSONNumber.Create(FieldValue.AsExtended));
                end;
              tkUString, tkLString, tkWString, tkString:
                TJSONObject(Result).AddPair(Field.Name, TJSONString.Create(FieldValue.AsString));
              tkSet:
                TJSONObject(Result).AddPair(Field.Name, TJSONString.Create(FieldValue.ToString));
              tkDynArray:
                begin
                  // 动态数组处理
                  // 处理字符串数组
                  if FieldValue.TypeInfo = System.TypeInfo(TArray<string>) then
                  begin
                    var JsonArray := TJSONArray.Create;
                    var StrArray := FieldValue.AsType<TArray<string>>;
                    for var I := 0 to High(StrArray) do
                      JsonArray.Add(StrArray[I]);
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  // 处理整数数组
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<Integer>) then
                  begin
                    var JsonArray := TJSONArray.Create;
                    var IntArray := FieldValue.AsType<TArray<Integer>>;
                    for var I := 0 to High(IntArray) do
                      JsonArray.AddElement(TJSONNumber.Create(IntArray[I]));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<Int64>) then
                  begin
                    var JsonArray := TJSONArray.Create;
                    var Int64Array := FieldValue.AsType<TArray<Int64>>;
                    for var I := 0 to High(Int64Array) do
                      JsonArray.AddElement(TJSONNumber.Create(Int64Array[I]));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  // 处理浮点数组
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<Double>) then
                  begin
                    var JsonArray := TJSONArray.Create;
                    var DoubleArray := FieldValue.AsType<TArray<Double>>;
                    for var I := 0 to High(DoubleArray) do
                      JsonArray.AddElement(TJSONNumber.Create(DoubleArray[I]));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<Single>) then
                  begin
                    var JsonArray := TJSONArray.Create;
                    var SingleArray := FieldValue.AsType<TArray<Single>>;
                    for var I := 0 to High(SingleArray) do
                      JsonArray.AddElement(TJSONNumber.Create(SingleArray[I]));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<Currency>) then
                  begin
                    var JsonArray := TJSONArray.Create;
                    var CurrencyArray := FieldValue.AsType<TArray<Currency>>;
                    for var I := 0 to High(CurrencyArray) do
                      JsonArray.AddElement(TJSONNumber.Create(CurrencyArray[I]));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  // 处理日期时间数组
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<TDate>) then
                  begin
                    var JsonArray := TJSONArray.Create;
                    var DateArray := FieldValue.AsType<TArray<TDate>>;
                    for var I := 0 to High(DateArray) do
                      JsonArray.AddElement(TJSONString.Create(FormatDateTime('yyyy-mm-dd', DateArray[I], Options.CustomFormat)));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<TDateTime>) then
                  begin
                    var JsonArray := TJSONArray.Create;
                    var DateTimeArray := FieldValue.AsType<TArray<TDateTime>>;
                    for var I := 0 to High(DateTimeArray) do
                      JsonArray.AddElement(TJSONString.Create(FormatDateTime('yyyy-mm-dd hh:nn:ss', DateTimeArray[I], Options.CustomFormat)));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<TTime>) then
                  begin
                    var JsonArray := TJSONArray.Create;
                    var TimeArray := FieldValue.AsType<TArray<TTime>>;
                    for var I := 0 to High(TimeArray) do
                      JsonArray.AddElement(TJSONString.Create(FormatDateTime('hh:nn:ss', TimeArray[I], Options.CustomFormat)));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  // 处理布尔数组
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<Boolean>) then
                  begin
                    var JsonArray := TJSONArray.Create;
                    var BoolArray := FieldValue.AsType<TArray<Boolean>>;
                    for var I := 0 to High(BoolArray) do
                      JsonArray.AddElement(TJSONBool.Create(BoolArray[I]));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  else
                  begin
                    // 处理其他类型的动态数组（包括记录数组和枚举数组）
                    // 获取元素类型信息
                    var ElementType := Ctx.GetType(FieldValue.TypeInfo^.TypeData^.DynArrElType^);
                    if ElementType <> nil then
                    begin
                      // 使用SerializeRecordArray处理记录数组
                      var RecordArray := SerializeRecordArray(FieldValue, Field.FieldType, Options, Ctx);
                      if RecordArray <> nil then
                        TJSONObject(Result).AddPair(Field.Name, RecordArray);
                    end
                    else
                      raise TJsonConvertException.Create(Format('不支持的动态数组类型: %s', [string(FieldValue.TypeInfo^.Name)]), 7003);
                  end;
                end;
            end;
          end;
        end;
      end;

  else
    raise TJsonConvertException.Create('不支持的类型: ' + string(TypeInfo^.Name), 7001);
  end;
end;

{ SerializeRecordArray }

class function TJsonRecordConverter.SerializeRecordArray(const ArrayValue: TValue; const ElementType: TRttiType; const Options: TConvertOptions; const Ctx: TRttiContext): TJSONArray;
var
  I: Integer;
  ArrayLength: Integer;
  ElementValue: TValue;
  ElementJson: TJSONValue;
  ElementRecordType: TRttiType;
  Field: TRttiField;
  FieldValue: TValue;
begin
  Result := TJSONArray.Create;

  try
    // 获取数组长度
    ArrayLength := ArrayValue.GetArrayLength;

    // 序列化每个元素
    for I := 0 to ArrayLength - 1 do
    begin
      ElementValue := ArrayValue.GetArrayElement(I);

      // 检查元素类型
      if ElementValue.TypeInfo^.Kind = tkRecord then
      begin
        // 处理记录元素（包括匿名记录）
        ElementJson := TJSONObject.Create;
        try
          // 获取记录类型信息
          ElementRecordType := Ctx.GetType(ElementValue.TypeInfo);

          // 遍历所有字段
          for Field in ElementRecordType.GetFields do
          begin
            try
              FieldValue := Field.GetValue(ElementValue.GetReferenceToRawData);
              if not FieldValue.IsEmpty then
              begin
                // 根据字段类型转换为JSON
                case FieldValue.TypeInfo^.Kind of
                  tkInteger, tkInt64:
                    TJSONObject(ElementJson).AddPair(Field.Name, TJSONNumber.Create(FieldValue.AsInt64));
                  tkFloat:
                    begin
                      if FieldValue.TypeInfo = System.TypeInfo(TDate) then
                        TJSONObject(ElementJson).AddPair(Field.Name, TJSONString.Create(FormatDateTime('yyyy-mm-dd', FieldValue.AsExtended, Options.CustomFormat)))
                      else if FieldValue.TypeInfo = System.TypeInfo(TDateTime) then
                        TJSONObject(ElementJson).AddPair(Field.Name, TJSONString.Create(FormatDateTime('yyyy-mm-dd hh:nn:ss', FieldValue.AsExtended, Options.CustomFormat)))
                      else if FieldValue.TypeInfo = System.TypeInfo(TTime) then
                        TJSONObject(ElementJson).AddPair(Field.Name, TJSONString.Create(FormatDateTime('hh:nn:ss', FieldValue.AsExtended, Options.CustomFormat)))
                      else
                        TJSONObject(ElementJson).AddPair(Field.Name, TJSONNumber.Create(FieldValue.AsExtended));
                    end;
                  tkUString, tkLString, tkWString, tkString:
                    TJSONObject(ElementJson).AddPair(Field.Name, TJSONString.Create(FieldValue.AsString));
                  tkRecord:
                    begin
                      // 处理嵌套记录类型
                      var NestedJson := TValueToJsonValue(FieldValue, Options, Ctx);
                      if NestedJson <> nil then
                        TJSONObject(ElementJson).AddPair(Field.Name, NestedJson);
                    end;
                  tkDynArray:
                    begin
                      // 处理动态数组类型 - 需要特殊处理字符串数组
                      var ArrayElementType := Ctx.GetType(FieldValue.TypeInfo^.TypeData^.DynArrElType^);
                      if ArrayElementType <> nil then
                      begin
                        if ArrayElementType.TypeKind in [tkUString, tkLString, tkWString, tkString] then
                        begin
                          // 字符串数组特殊处理 - 使用更安全的方法
                          var StrArrayJson := TJSONArray.Create;
                          try
                             // 获取数组长度
                            var StrArrayLength := FieldValue.GetArrayLength;
                            for var J := 0 to StrArrayLength - 1 do
                            begin
                              var ArrayElement := FieldValue.GetArrayElement(J);
                              if not ArrayElement.IsEmpty then
                                StrArrayJson.Add(ArrayElement.AsString);
                            end;
                            TJSONObject(ElementJson).AddPair(Field.Name, StrArrayJson);
                          except
                            StrArrayJson.Free;
                            raise;
                          end;
                        end
                        else
                        begin
                          // 其他类型的动态数组
                          var ArrayJson := TValueToJsonValue(FieldValue, Options, Ctx);
                          if ArrayJson <> nil then
                            TJSONObject(ElementJson).AddPair(Field.Name, ArrayJson);
                        end;
                      end;
                    end;
                  tkEnumeration:
                    begin
                      // 处理枚举类型
                      if FieldValue.TypeInfo = System.TypeInfo(Boolean) then
                        TJSONObject(ElementJson).AddPair(Field.Name, TJSONBool.Create(FieldValue.AsBoolean))
                      else
                      begin
                        // 非Boolean枚举，序列化为整数
                        TJSONObject(ElementJson).AddPair(Field.Name, TJSONNumber.Create(FieldValue.AsOrdinal));
                      end;
                    end;
                else
                  // 对于不支持的类型，使用字符串表示
                  TJSONObject(ElementJson).AddPair(Field.Name, TJSONString.Create(FieldValue.ToString));
                end;
              end;
            except
              on E: Exception do
                raise TJsonConvertException.Create(Format('字段 %s 序列化失败: %s', [Field.Name, E.Message]), 9103);
            end;
          end;

          Result.AddElement(ElementJson);
        except
          on E: Exception do
          begin
            ElementJson.Free;
            raise;
          end;
        end;
      end
      else
      begin
        // 对于非记录类型，使用通用转换
        ElementJson := TValueToJsonValue(ElementValue, Options, Ctx);
        if ElementJson <> nil then
          Result.AddElement(ElementJson);
      end;
    end;

  except
    on E: Exception do
    begin
      Result.Free;
      raise TJsonConvertException.Create('序列化记录数组失败: ' + E.Message, 9102);
    end;
  end;
end;

{ ParseRecordArray }

class function TJsonRecordConverter.ParseRecordArray(JsonArray: TJSONArray; ArrayType: TRttiDynamicArrayType; const FieldName: string; const Options: TConvertOptions; const Ctx: TRttiContext): TValue;
var
  I: Integer;
  JsonElement: TJSONValue;
  JsonObj: TJSONObject;
  ElementValue: TValue;
  ElementRecord: Pointer;
  NestedFields: TArray<TRttiField>;
  NestedField: TRttiField;
  JsonFieldValue: TJSONValue;
  RecordValues: TArray<TValue>;
  ArrayPtr: Pointer;
  TargetElement: TValue;
  TargetRecord: Pointer;
  SourceRecord: Pointer;
  ArrayPointer: Pointer;
  TargetPointer: Pointer;
  SourcePointer: Pointer;
  ElementSize: Integer;
  TargetArrayPtr: Pointer;
begin
  if JsonArray.Count = 0 then
  begin
    // 空数组，返回空值
    TValue.Make(nil, ArrayType.Handle, Result);
    Exit;
  end;

  try
    // 获取元素类型
    var ElementType := ArrayType.ElementType;

    // 获取记录字段信息
    NestedFields := ElementType.GetFields;

    // 创建临时数组存储所有记录值
    SetLength(RecordValues, JsonArray.Count);

    // 处理每个JSON对象
    for I := 0 to JsonArray.Count - 1 do
    begin
      JsonElement := JsonArray.Items[I];
      if JsonElement is TJSONObject then
      begin
        JsonObj := JsonElement as TJSONObject;

        // 创建记录元素
        TValue.Make(nil, ElementType.Handle, RecordValues[I]);
        ElementRecord := RecordValues[I].GetReferenceToRawData;

        // 初始化记录内存
        FillChar(ElementRecord^, ElementType.TypeSize, 0);

        // 填充记录字段
        for NestedField in NestedFields do
        begin
          JsonFieldValue := JsonObj.GetValue(NestedField.Name);
          if JsonFieldValue = nil then
            Continue;

          // 递归处理嵌套字段
          JsonValueToField(JsonFieldValue, NestedField, ElementRecord, Options, Ctx);
        end;
      end
      else
        raise TJsonConvertException.Create('数组元素必须是JSON对象: ' + FieldName, 9201);
    end;

    // 创建结果动态数组
    if JsonArray.Count > 0 then
    begin
      try
        // 创建动态数组指针
        Result := TValue.Empty;

        // 创建动态数组
        var ArrayLength: Integer := JsonArray.Count;
        TargetArrayPtr := nil;

        // 检查是否为记录类型
        if ElementType.TypeKind <> tkRecord then
          raise Exception.Create('元素类型不是记录类型');

        DynArraySetLength(TargetArrayPtr, ArrayType.Handle, 1, @ArrayLength);

        // 创建TValue包装
        TValue.Make(@TargetArrayPtr, ArrayType.Handle, Result);

      except
        on E: Exception do
        begin
          raise;
        end;
      end;

      // 使用RTTI正确复制记录数据（支持托管类型）
      for I := 0 to JsonArray.Count - 1 do
      begin
        try
          // 检查RecordValues数组
          if I > High(RecordValues) then
            raise Exception.Create('索引超出RecordValues范围');

          // 获取目标数组元素指针
          var TargetRecPtr := PByte(TargetArrayPtr) + (I * ElementType.TypeSize);

          // 使用RTTI正确复制记录数据（处理托管类型）
          try
            // 使用RTTI复制所有字段
            for var Field in NestedFields do
            begin
              var SourceFieldValue := Field.GetValue(RecordValues[I].GetReferenceToRawData);
              Field.SetValue(TargetRecPtr, SourceFieldValue);
            end;
          except
            on E: Exception do
            begin
              raise;
            end;
          end;

        except
          on E: Exception do
          begin
            raise;
          end;
        end;
      end;
    end
    else
    begin
      // 空数组
      TValue.Make(nil, ElementType.Handle, Result);
    end;

  except
    on E: Exception do
    begin
      // 清理临时数组
      for I := 0 to High(RecordValues) do
        RecordValues[I] := TValue.Empty;

      if E is TJsonConvertException then
        raise
      else
        raise TJsonConvertException.Create(Format('解析记录数组失败: %s', [E.Message]), 9202);
    end;
  end;
end;

{ JsonValueToField }

class procedure TJsonRecordConverter.JsonValueToField(JsonValue: TJSONValue; Field: TRttiField; Rec: Pointer; const Options: TConvertOptions; const Ctx: TRttiContext);
var
  FieldType: TRttiType;
  JsonArray: TJSONArray;
  JsonNumber: TJSONNumber;
  JsonString: TJSONString;
  JsonBool: TJSONBool;
  FieldValue: TValue;
  DateValue: TDateTime;
  Arr: TArray<string>;
  i: Integer;
begin
  FieldType := Field.FieldType;
  if FieldType = nil then
    Exit;

  case FieldType.TypeKind of
    tkInteger, tkInt64:
      begin
        if JsonValue is TJSONNumber then
        begin
          JsonNumber := TJSONNumber(JsonValue);
          FieldValue := JsonNumber.AsInt64;
          Field.SetValue(Rec, FieldValue);
        end
        else if JsonValue is TJSONString then
        begin
          JsonString := TJSONString(JsonValue);
          FieldValue := StrToInt64(JsonString.Value);
          Field.SetValue(Rec, FieldValue);
        end;
      end;

    tkEnumeration:
      begin
        if FieldType.Handle = System.TypeInfo(Boolean) then
        begin
          if JsonValue is TJSONBool then
          begin
            JsonBool := TJSONBool(JsonValue);
            FieldValue := JsonBool.AsBoolean;
            Field.SetValue(Rec, FieldValue);
          end
          else if JsonValue is TJSONNumber then
          begin
            JsonNumber := TJSONNumber(JsonValue);
            FieldValue := JsonNumber.AsInt <> 0;
            Field.SetValue(Rec, FieldValue);
          end;
        end
        else
        begin
          // 非Boolean枚举类型，直接使用序数值
          if JsonValue is TJSONNumber then
          begin
            JsonNumber := TJSONNumber(JsonValue);
            var OrdinalValue := JsonNumber.AsInt;
            TValue.Make(@OrdinalValue, FieldType.Handle, FieldValue);
            Field.SetValue(Rec, FieldValue);
          end
          else if JsonValue is TJSONString then
          begin
            // 如果JSON中是字符串形式的数字，也支持解析
            JsonString := TJSONString(JsonValue);
            var OrdinalValue := StrToInt(JsonString.Value);
            TValue.Make(@OrdinalValue, FieldType.Handle, FieldValue);
            Field.SetValue(Rec, FieldValue);
          end;
        end;
      end;

    tkFloat:
      begin
        // 根据具体类型进行差异化反序列化，确保往返一致性
        if FieldType.Handle = System.TypeInfo(TDate) then
        begin
          if JsonValue is TJSONString then
          begin
            JsonString := TJSONString(JsonValue);
            try
              // TDate类型仅解析日期部分，使用自定义格式
              // 使用自定义格式解析，确保与序列化格式一致
              DateValue := StrToDate(JsonString.Value, Options.CustomFormat);
              FieldValue := DateValue;
              Field.SetValue(Rec, FieldValue);
            except
              on E: Exception do
                raise TJsonConvertException.Create(Format('TDate日期格式错误: %s, 值: %s (期望格式: yyyy-mm-dd)', [E.Message, JsonString.Value]), 8002);
            end;
          end;
        end
        else if FieldType.Handle = System.TypeInfo(TDateTime) then
        begin
          if JsonValue is TJSONString then
          begin
            JsonString := TJSONString(JsonValue);
            try
              // TDateTime类型解析完整日期时间，使用自定义格式
              // 使用自定义格式解析，确保与序列化格式一致
              DateValue := StrToDateTime(JsonString.Value, Options.CustomFormat);
              FieldValue := DateValue;
              Field.SetValue(Rec, FieldValue);
            except
              on E: Exception do
                raise TJsonConvertException.Create(Format('TDateTime日期时间格式错误: %s, 值: %s (期望格式: %s)', [E.Message, JsonString.Value, 'yyyy-mm-dd hh:nn:ss']), 8002);
            end;
          end;
        end
        else if FieldType.Handle = System.TypeInfo(TTime) then
        begin
          if JsonValue is TJSONString then
          begin
            JsonString := TJSONString(JsonValue);
            try
              // TTime类型处理，使用自定义格式
              // 使用自定义格式解析，确保与序列化格式一致
              DateValue := StrToTime(JsonString.Value, Options.CustomFormat);
              FieldValue := DateValue;
              Field.SetValue(Rec, FieldValue);
            except
              on E: Exception do
                raise TJsonConvertException.Create(Format('TTime时间格式错误: %s, 值: %s', [E.Message, JsonString.Value]), 8002);
            end;
          end;
        end
        else
        begin
          if JsonValue is TJSONNumber then
          begin
            JsonNumber := TJSONNumber(JsonValue);
            FieldValue := JsonNumber.AsDouble;
            Field.SetValue(Rec, FieldValue);
          end
          else if JsonValue is TJSONString then
          begin
            JsonString := TJSONString(JsonValue);
            FieldValue := StrToFloat(JsonString.Value);
            Field.SetValue(Rec, FieldValue);
          end;
        end;
      end;

    tkUString, tkLString, tkWString, tkString:
      begin
        if JsonValue is TJSONString then
        begin
          JsonString := TJSONString(JsonValue);
          FieldValue := JsonString.Value;
          Field.SetValue(Rec, FieldValue);
        end;
      end;

    tkSet:
      begin
        if JsonValue is TJSONString then
        begin
          JsonString := TJSONString(JsonValue);
          try
            // 简化的集合处理，直接使用字符串值
            FieldValue := JsonString.Value;
            Field.SetValue(Rec, FieldValue);
          except
            on E: Exception do
              raise TJsonConvertException.Create('集合格式错误: ' + E.Message, 8003);
          end;
        end;
      end;

    tkRecord:
      begin
        if JsonValue is TJSONObject then
        begin
          // 处理嵌套结构体
          HandleNestedRecord(JsonValue as TJSONObject, Field, Rec, Options, Ctx);
        end
        else
          raise TJsonConvertException.Create('嵌套结构体JSON格式错误: ' + string(FieldType.Name), 8004);
      end;

    tkDynArray:
      begin
        if (JsonValue is TJSONArray) then
        begin
          JsonArray := JsonValue as TJSONArray;

          if (FieldType is TRttiDynamicArrayType) then
          begin
            var ArrayType := FieldType as TRttiDynamicArrayType;
            var ElementType := ArrayType.ElementType;

            // 处理字符串数组
            if (ElementType <> nil) and (ElementType.TypeKind in [tkUString, tkLString, tkWString, tkString]) then
            begin
              // 主要处理Unicode字符串数组（tkUString）
              if ElementType.TypeKind = tkUString then
              begin
                var StrArr: TArray<string>;
                SetLength(StrArr, JsonArray.Count);
                for i := 0 to JsonArray.Count - 1 do
                begin
                  if JsonArray.Items[i] is TJSONString then
                    StrArr[i] := (JsonArray.Items[i] as TJSONString).Value
                  else
                    raise TJsonConvertException.Create('数组元素类型不匹配: ' + Field.Name, 8005);
                end;

                // 使用字段的实际类型句柄创建TValue，避免类型转换错误
                var StringFieldValue: TValue;
                TValue.Make(@StrArr, FieldType.Handle, StringFieldValue);
                Field.SetValue(Rec, StringFieldValue);
              end
              else
              begin
                // 处理其他字符串类型，转换为Unicode字符串
                var StrArr: TArray<string>;
                SetLength(StrArr, JsonArray.Count);
                for i := 0 to JsonArray.Count - 1 do
                begin
                  if JsonArray.Items[i] is TJSONString then
                    StrArr[i] := (JsonArray.Items[i] as TJSONString).Value
                  else
                    raise TJsonConvertException.Create('数组元素类型不匹配: ' + Field.Name, 8005);
                end;

                // 根据目标类型创建相应的数组
                case ElementType.TypeKind of
                  tkLString:
                    begin
                      var AnsiArr: TArray<AnsiString>;
                      SetLength(AnsiArr, Length(StrArr));
                      for var j := 0 to High(StrArr) do
                        AnsiArr[j] := AnsiString(StrArr[j]);

                      // 使用字段的实际类型句柄创建TValue，避免类型转换错误
                      var AnsiFieldValue: TValue;
                      TValue.Make(@AnsiArr, FieldType.Handle, AnsiFieldValue);
                      Field.SetValue(Rec, AnsiFieldValue);
                    end;
                  tkWString:
                    begin
                      var WideArr: TArray<WideString>;
                      SetLength(WideArr, Length(StrArr));
                      for var j := 0 to High(StrArr) do
                        WideArr[j] := WideString(StrArr[j]);

                      // 使用字段的实际类型句柄创建TValue，避免类型转换错误
                      var WideFieldValue: TValue;
                      TValue.Make(@WideArr, FieldType.Handle, WideFieldValue);
                      Field.SetValue(Rec, WideFieldValue);
                    end;
                  tkString:
                    begin
                      var ShortArr: TArray<ShortString>;
                      SetLength(ShortArr, Length(StrArr));
                      for var j := 0 to High(StrArr) do
                        ShortArr[j] := ShortString(StrArr[j]);

                      // 使用字段的实际类型句柄创建TValue，避免类型转换错误
                      var ShortFieldValue: TValue;
                      TValue.Make(@ShortArr, FieldType.Handle, ShortFieldValue);
                      Field.SetValue(Rec, ShortFieldValue);
                    end;
                end;
              end;
            end
            // 处理整数数组
            else if (ElementType <> nil) and (ElementType.TypeKind in [tkInteger, tkInt64]) then
            begin
              if ElementType.TypeKind = tkInteger then
              begin
                var IntArr: TArray<Integer>;
                SetLength(IntArr, JsonArray.Count);
                for i := 0 to JsonArray.Count - 1 do
                begin
                  if JsonArray.Items[i] is TJSONNumber then
                    IntArr[i] := (JsonArray.Items[i] as TJSONNumber).AsInt
                  else if JsonArray.Items[i] is TJSONString then
                    IntArr[i] := StrToInt((JsonArray.Items[i] as TJSONString).Value)
                  else
                    raise TJsonConvertException.Create('数组元素类型不匹配: ' + Field.Name, 8005);
                end;

                var IntFieldValue: TValue;
                TValue.Make(@IntArr, FieldType.Handle, IntFieldValue);
                Field.SetValue(Rec, IntFieldValue);
              end
              else if ElementType.TypeKind = tkInt64 then
              begin
                var Int64Arr: TArray<Int64>;
                SetLength(Int64Arr, JsonArray.Count);
                for i := 0 to JsonArray.Count - 1 do
                begin
                  if JsonArray.Items[i] is TJSONNumber then
                    Int64Arr[i] := (JsonArray.Items[i] as TJSONNumber).AsInt64
                  else if JsonArray.Items[i] is TJSONString then
                    Int64Arr[i] := StrToInt64((JsonArray.Items[i] as TJSONString).Value)
                  else
                    raise TJsonConvertException.Create('数组元素类型不匹配: ' + Field.Name, 8005);
                end;

                var Int64FieldValue: TValue;
                TValue.Make(@Int64Arr, FieldType.Handle, Int64FieldValue);
                Field.SetValue(Rec, Int64FieldValue);
              end;
            end
            // 处理浮点数组和日期时间数组（它们都是tkFloat类型）
            else if (ElementType <> nil) and (ElementType.TypeKind = tkFloat) then
            begin
              if ElementType.Handle = System.TypeInfo(Double) then
              begin
                var DoubleArr: TArray<Double>;
                SetLength(DoubleArr, JsonArray.Count);
                for i := 0 to JsonArray.Count - 1 do
                begin
                  if JsonArray.Items[i] is TJSONNumber then
                    DoubleArr[i] := (JsonArray.Items[i] as TJSONNumber).AsDouble
                  else if JsonArray.Items[i] is TJSONString then
                    DoubleArr[i] := StrToFloat((JsonArray.Items[i] as TJSONString).Value)
                  else
                    raise TJsonConvertException.Create('数组元素类型不匹配: ' + Field.Name, 8005);
                end;

                var DoubleFieldValue: TValue;
                TValue.Make(@DoubleArr, FieldType.Handle, DoubleFieldValue);
                Field.SetValue(Rec, DoubleFieldValue);
              end
              else if ElementType.Handle = System.TypeInfo(Single) then
              begin
                var SingleArr: TArray<Single>;
                SetLength(SingleArr, JsonArray.Count);
                for i := 0 to JsonArray.Count - 1 do
                begin
                  if JsonArray.Items[i] is TJSONNumber then
                    SingleArr[i] := (JsonArray.Items[i] as TJSONNumber).AsDouble
                  else if JsonArray.Items[i] is TJSONString then
                    SingleArr[i] := StrToFloat((JsonArray.Items[i] as TJSONString).Value)
                  else
                    raise TJsonConvertException.Create('数组元素类型不匹配: ' + Field.Name, 8005);
                end;

                var SingleFieldValue: TValue;
                TValue.Make(@SingleArr, FieldType.Handle, SingleFieldValue);
                Field.SetValue(Rec, SingleFieldValue);
              end
              else if ElementType.Handle = System.TypeInfo(Currency) then
              begin
                var CurrencyArr: TArray<Currency>;
                SetLength(CurrencyArr, JsonArray.Count);
                for i := 0 to JsonArray.Count - 1 do
                begin
                  if JsonArray.Items[i] is TJSONNumber then
                    CurrencyArr[i] := (JsonArray.Items[i] as TJSONNumber).AsDouble
                  else if JsonArray.Items[i] is TJSONString then
                    CurrencyArr[i] := StrToCurr((JsonArray.Items[i] as TJSONString).Value)
                  else
                    raise TJsonConvertException.Create('数组元素类型不匹配: ' + Field.Name, 8005);
                end;

                var CurrencyFieldValue: TValue;
                TValue.Make(@CurrencyArr, FieldType.Handle, CurrencyFieldValue);
                Field.SetValue(Rec, CurrencyFieldValue);
              end
              else if ElementType.Handle = System.TypeInfo(TDate) then
              begin
                var DateArr: TArray<TDate>;
                SetLength(DateArr, JsonArray.Count);
                for i := 0 to JsonArray.Count - 1 do
                begin
                  if JsonArray.Items[i] is TJSONString then
                    DateArr[i] := StrToDate((JsonArray.Items[i] as TJSONString).Value, Options.CustomFormat)
                  else
                    raise TJsonConvertException.Create('数组元素类型不匹配: ' + Field.Name, 8005);
                end;

                var DateFieldValue: TValue;
                TValue.Make(@DateArr, FieldType.Handle, DateFieldValue);
                Field.SetValue(Rec, DateFieldValue);
              end
              else if ElementType.Handle = System.TypeInfo(TDateTime) then
              begin
                var DateTimeArr: TArray<TDateTime>;
                SetLength(DateTimeArr, JsonArray.Count);
                for i := 0 to JsonArray.Count - 1 do
                begin
                  if JsonArray.Items[i] is TJSONString then
                    DateTimeArr[i] := StrToDateTime((JsonArray.Items[i] as TJSONString).Value, Options.CustomFormat)
                  else
                    raise TJsonConvertException.Create('数组元素类型不匹配: ' + Field.Name, 8005);
                end;

                var DateTimeFieldValue: TValue;
                TValue.Make(@DateTimeArr, FieldType.Handle, DateTimeFieldValue);
                Field.SetValue(Rec, DateTimeFieldValue);
              end
              else if ElementType.Handle = System.TypeInfo(TTime) then
              begin
                var TimeArr: TArray<TTime>;
                SetLength(TimeArr, JsonArray.Count);
                for i := 0 to JsonArray.Count - 1 do
                begin
                  if JsonArray.Items[i] is TJSONString then
                    TimeArr[i] := StrToTime((JsonArray.Items[i] as TJSONString).Value, Options.CustomFormat)
                  else
                    raise TJsonConvertException.Create('数组元素类型不匹配: ' + Field.Name, 8005);
                end;

                var TimeFieldValue: TValue;
                TValue.Make(@TimeArr, FieldType.Handle, TimeFieldValue);
                Field.SetValue(Rec, TimeFieldValue);
              end;
            end
            // 处理布尔数组
            else if (ElementType <> nil) and (ElementType.TypeKind = tkEnumeration) and (ElementType.Handle = System.TypeInfo(Boolean)) then
            begin
              var BoolArr: TArray<Boolean>;
              SetLength(BoolArr, JsonArray.Count);
              for i := 0 to JsonArray.Count - 1 do
              begin
                if JsonArray.Items[i] is TJSONBool then
                  BoolArr[i] := (JsonArray.Items[i] as TJSONBool).AsBoolean
                else if JsonArray.Items[i] is TJSONNumber then
                  BoolArr[i] := (JsonArray.Items[i] as TJSONNumber).AsInt <> 0
                else
                  raise TJsonConvertException.Create('数组元素类型不匹配: ' + Field.Name, 8005);
              end;

              var BoolFieldValue: TValue;
              TValue.Make(@BoolArr, FieldType.Handle, BoolFieldValue);
              Field.SetValue(Rec, BoolFieldValue);
            end
            else
            begin
              // 处理记录数组或其他类型的数组
              FieldValue := ParseRecordArray(JsonArray, ArrayType, Field.Name, Options, Ctx);
              Field.SetValue(Rec, FieldValue);
            end;
          end
          else
          begin
            raise TJsonConvertException.Create('不支持的数组类型: ' + string(FieldType.Name), 8007);
          end;
        end
        else
          raise TJsonConvertException.Create('数组格式错误: ' + string(FieldType.Name), 8006);
      end;

  else
    raise TJsonConvertException.Create('不支持的字段类型: ' + string(FieldType.Name), 8001);
  end;
end;

{ HandleNestedRecord }

class procedure TJsonRecordConverter.HandleNestedRecord(JsonObj: TJSONObject; Field: TRttiField; Rec: Pointer; const Options: TConvertOptions; const Ctx: TRttiContext);
var
  NestedRecType: TRttiType;
  NestedFields: TArray<TRttiField>;
  NestedField: TRttiField;
  NestedFieldValue: TValue;
  JsonFieldValue: TJSONValue;
  NestedRec: Pointer;
  FieldType: TRttiType;
begin
  FieldType := Field.FieldType;
  if FieldType = nil then
    Exit;

  if FieldType.TypeKind <> tkRecord then
    Exit;

  NestedRecType := Ctx.GetType(FieldType.Handle);
  if NestedRecType = nil then
    Exit;

  // 获取嵌套结构体的指针
  NestedFieldValue := Field.GetValue(Rec);
  NestedRec := NestedFieldValue.GetReferenceToRawData;

  NestedFields := NestedRecType.GetFields;

  for NestedField in NestedFields do
  begin
    JsonFieldValue := JsonObj.GetValue(NestedField.Name);
    if JsonFieldValue = nil then
      Continue;

    // 递归处理嵌套字段
    TJsonRecordConverter.JsonValueToField(JsonFieldValue, NestedField, NestedRec, Options, Ctx);
  end;

  // 将处理后的值设置回原始字段
  Field.SetValue(Rec, NestedFieldValue);
end;

{ RecordToJson }

class function TJsonRecordConverter.RecordToJson<T>(const Rec: T; const Options: TConvertOptions): string;
var
  JsonObj: TJSONObject;
  Ctx: TRttiContext;
  RecType: TRttiType;
  Fields: TArray<TRttiField>;
  Field: TRttiField;
  FieldValue: TValue;
  FieldName: string;
  TypeInfo: PTypeInfo;
  JsonArray: TJSONArray;
  Arr: TArray<string>;
  Item: string;
begin
  JsonObj := nil;
  Ctx := TRttiContext.Create;
  try
    RecType := Ctx.GetType(System.TypeInfo(T));
    if RecType = nil then
      raise TJsonConvertException.Create('无法获取类型信息', 1001);

    if RecType.TypeKind <> tkRecord then
      raise TJsonConvertException.Create('类型必须是record类型', 1002);

    JsonObj := TJSONObject.Create;
    Fields := RecType.GetFields;

    for Field in Fields do
    begin
      FieldName := Field.Name;
      FieldValue := Field.GetValue(@Rec);

      if Options.SkipNullValues and FieldValue.IsEmpty then
        Continue;

      // 简化的类型转换
      TypeInfo := FieldValue.TypeInfo;
      if TypeInfo = nil then
        Continue;

      case TypeInfo^.Kind of
        tkInteger, tkInt64:
          JsonObj.AddPair(FieldName, TJSONNumber.Create(FieldValue.AsInt64));

        tkEnumeration:
          begin
            if TypeInfo = System.TypeInfo(Boolean) then
              JsonObj.AddPair(FieldName, TJSONBool.Create(FieldValue.AsBoolean))
            else
              JsonObj.AddPair(FieldName, TJSONNumber.Create(FieldValue.AsOrdinal));
          end;

        tkFloat:
          begin
            // 根据具体类型进行差异化处理，确保往返一致性
            if TypeInfo = System.TypeInfo(TDate) then
            begin
              // TDate类型仅保留日期部分，使用自定义格式
              JsonObj.AddPair(FieldName, TJSONString.Create(FormatDateTime('yyyy-mm-dd', FieldValue.AsExtended, Options.CustomFormat)));
            end
            else if TypeInfo = System.TypeInfo(TDateTime) then
            begin
              // TDateTime类型保留完整日期时间，使用自定义格式
              JsonObj.AddPair(FieldName, TJSONString.Create(FormatDateTime('yyyy-mm-dd hh:nn:ss', FieldValue.AsExtended, Options.CustomFormat)));
            end
            else if TypeInfo = System.TypeInfo(TTime) then
            begin
              // TTime类型处理，使用自定义格式
              JsonObj.AddPair(FieldName, TJSONString.Create(FormatDateTime('hh:nn:ss', FieldValue.AsExtended, Options.CustomFormat)));
            end
            else
              JsonObj.AddPair(FieldName, TJSONNumber.Create(FieldValue.AsExtended));
          end;

        tkUString, tkLString, tkWString, tkString:
          JsonObj.AddPair(FieldName, TJSONString.Create(FieldValue.AsString));

        tkSet:
          JsonObj.AddPair(FieldName, TJSONString.Create(FieldValue.ToString));

        tkDynArray:
          begin
            // 处理字符串数组
            if TypeInfo = System.TypeInfo(TArray<string>) then
            begin
              JsonArray := TJSONArray.Create;
              Arr := FieldValue.AsType<TArray<string>>;
              for Item in Arr do
                JsonArray.Add(Item);
              JsonObj.AddPair(FieldName, JsonArray);
            end
            else
            begin
              // 处理记录数组
              JsonArray := SerializeRecordArray(FieldValue, Field.FieldType, Options, Ctx);
              if JsonArray <> nil then
                JsonObj.AddPair(FieldName, JsonArray);
            end;
          end;

        tkRecord:
          begin
            JsonObj.AddPair(FieldName, TValueToJsonValue(FieldValue, Options, Ctx));
          end;

      else
          // 不支持的类型，跳过
        Continue;
      end;
    end;

    Result := JsonObj.ToString;
  except
    on E: Exception do
    begin
      if Assigned(JsonObj) then
        JsonObj.Free;
      if E is TJsonConvertException then
        raise
      else
        raise TJsonConvertException.Create(Format('结构体转JSON失败: %s', [E.Message]), 2001);
    end;
  end;

  if Assigned(JsonObj) then
    JsonObj.Free;
  Ctx.Free;
end;

{ InitializeRecordFields }

class procedure TJsonRecordConverter.InitializeRecordFields(RecType: TRttiType; Rec: Pointer; const Options: TConvertOptions; const Ctx: TRttiContext);
var
  Fields: TArray<TRttiField>;
  Field: TRttiField;
  FieldValue: TValue;
  DefaultInt: Integer;
  DefaultFloat: Double;
  DefaultBool: Boolean;
  DefaultStr: string;
  DefaultDate: TDateTime;
  Arr: TArray<string>;
begin
  if RecType = nil then
    Exit;

  Fields := RecType.GetFields;
  
  for Field in Fields do
  begin
    if Field.FieldType = nil then
      Continue;

    // 根据字段类型设置适当的默认值
    case Field.FieldType.TypeKind of
      tkInteger, tkInt64:
        begin
          DefaultInt := 0;
          TValue.Make(@DefaultInt, Field.FieldType.Handle, FieldValue);
          Field.SetValue(Rec, FieldValue);
        end;
        
      tkEnumeration:
        begin
          if Field.FieldType.Handle = System.TypeInfo(Boolean) then
          begin
            DefaultBool := False;
            TValue.Make(@DefaultBool, Field.FieldType.Handle, FieldValue);
            Field.SetValue(Rec, FieldValue);
          end
          else
          begin
            // 对于其他枚举类型，设置为第一个枚举值（序数值为0）
            DefaultInt := 0;
            TValue.Make(@DefaultInt, Field.FieldType.Handle, FieldValue);
            Field.SetValue(Rec, FieldValue);
          end;
        end;
        
      tkFloat:
        begin
          DefaultFloat := 0.0;
          TValue.Make(@DefaultFloat, Field.FieldType.Handle, FieldValue);
          Field.SetValue(Rec, FieldValue);
        end;
        
      tkUString, tkLString, tkWString, tkString:
        begin
          DefaultStr := '';
          FieldValue := DefaultStr;
          Field.SetValue(Rec, FieldValue);
        end;
        
      tkDynArray:
        begin
          // 动态数组初始化为空数组
          Arr := [];
          TValue.Make(@Arr, Field.FieldType.Handle, FieldValue);
          Field.SetValue(Rec, FieldValue);
        end;
        
      tkRecord:
        begin
          // 对于嵌套结构体，递归初始化
          FieldValue := Field.GetValue(Rec);
          InitializeRecordFields(Field.FieldType, FieldValue.GetReferenceToRawData, Options, Ctx);
          Field.SetValue(Rec, FieldValue);
        end;
        
      tkSet:
        begin
          // 集合类型初始化为空
          DefaultInt := 0;
          TValue.Make(@DefaultInt, Field.FieldType.Handle, FieldValue);
          Field.SetValue(Rec, FieldValue);
        end;
    end;
  end;
end;

{ HandleUnknownFields }

class procedure TJsonRecordConverter.HandleUnknownFields(JsonObj: TJSONObject; RecType: TRttiType; const Options: TConvertOptions);
var
  JsonPair: TJSONPair;
  FieldName: string;
  FieldExists: Boolean;
  Fields: TArray<TRttiField>;
  UnknownFields: TStringList;
begin
  if (JsonObj = nil) or (RecType = nil) or not Options.StrictMode then
    Exit;

  Fields := RecType.GetFields;
  UnknownFields := TStringList.Create;
  try
    // 检查JSON中的每个字段是否存在于结构体中
    for JsonPair in JsonObj do
    begin
      FieldName := JsonPair.JsonString.Value;
      FieldExists := False;
      
      // 检查字段是否存在于结构体中
      for var Field in Fields do
      begin
        if SameText(Field.Name, FieldName) then
        begin
          FieldExists := True;
          Break;
        end;
      end;
      
      // 如果字段不存在于结构体中，记录未知字段
      if not FieldExists then
        UnknownFields.Add(FieldName);
    end;
    
    // 如果存在未知字段，在严格模式下抛出异常
    if UnknownFields.Count > 0 then
    begin
      raise TJsonConvertException.Create(
        Format('严格模式下发现未知字段：%s', [UnknownFields.DelimitedText]), 
        7001);
    end;
  finally
    UnknownFields.Free;
  end;
end;

class function TJsonRecordConverter.RecordToJson<T>(const Rec: T): string;
begin
  Result := RecordToJson<T>(Rec, FDefaultOptions);
end;

{ JsonToRecord }

class function TJsonRecordConverter.JsonToRecord<T>(const JsonStr: string; const Options: TConvertOptions): T;
var
  JsonObj: TJSONObject;
  Ctx: TRttiContext;
  RecType: TRttiType;
  Fields: TArray<TRttiField>;
  Field: TRttiField;
  JsonValue: TJSONValue;
begin
  JsonObj := nil;
  Ctx := TRttiContext.Create;
  try
    RecType := Ctx.GetType(System.TypeInfo(T));
    if RecType = nil then
      raise TJsonConvertException.Create('无法获取类型信息', 3001);

    if RecType.TypeKind <> tkRecord then
      raise TJsonConvertException.Create('类型必须是record类型', 3002);

    JsonObj := TJSONObject.ParseJSONValue(JsonStr) as TJSONObject;
    if JsonObj = nil then
      raise TJsonConvertException.Create('无效的JSON格式', 3003);

    Fields := RecType.GetFields;

    // 第一步：初始化所有字段为默认值（确保向后兼容性）
    InitializeRecordFields(RecType, @Result, Options, Ctx);

    // 在严格模式下，检查未知字段
    if Options.StrictMode then
      HandleUnknownFields(JsonObj, RecType, Options);

    // 第二步：从JSON中读取可用字段值并覆盖默认值
    for Field in Fields do
    begin
      JsonValue := JsonObj.GetValue(Field.Name);
      if JsonValue = nil then
        Continue;  // JSON中没有这个字段，保持默认值

      JsonValueToField(JsonValue, Field, @Result, Options, Ctx);
    end;
  except
    on E: Exception do
    begin
      if Assigned(JsonObj) then
        JsonObj.Free;
      if E is TJsonConvertException then
        raise
      else
        raise TJsonConvertException.Create(Format('JSON转结构体失败: %s', [E.Message]), 4001);
    end;
  end;

  if Assigned(JsonObj) then
    JsonObj.Free;
  Ctx.Free;
end;

class function TJsonRecordConverter.JsonToRecord<T>(const JsonStr: string): T;
begin
  Result := JsonToRecord<T>(JsonStr, FDefaultOptions);
end;

{ RecordToJsonFile }

class procedure TJsonRecordConverter.RecordToJsonFile<T>(const Rec: T; const FilePath: string; const Options: TConvertOptions);
var
  JsonStr: string;
  FileStream: TFileStream;
  Bytes: TBytes;
begin
  JsonStr := RecordToJson<T>(Rec, Options);

  FileStream := nil;
  try
    FileStream := TFileStream.Create(FilePath, fmCreate);
    Bytes := TEncoding.UTF8.GetBytes(JsonStr);
    FileStream.Write(Bytes[0], Length(Bytes));
  except
    on E: Exception do
    begin
      if Assigned(FileStream) then
        FileStream.Free;
      raise TJsonConvertException.Create('保存JSON文件失败: ' + E.Message, 5001);
    end;
  end;

  FileStream.Free;
end;

class procedure TJsonRecordConverter.RecordToJsonFile<T>(const Rec: T; const FilePath: string);
begin
  RecordToJsonFile<T>(Rec, FilePath, FDefaultOptions);
end;

{ JsonFileToRecord }

class function TJsonRecordConverter.JsonFileToRecord<T>(const FilePath: string; const Options: TConvertOptions): T;
var
  JsonStr: string;
  FileStream: TFileStream;
  Bytes: TBytes;
begin
  FileStream := nil;
  try
    FileStream := TFileStream.Create(FilePath, fmOpenRead);
    SetLength(Bytes, FileStream.Size);
    FileStream.Read(Bytes[0], FileStream.Size);
    JsonStr := TEncoding.UTF8.GetString(Bytes);
    Result := JsonToRecord<T>(JsonStr, Options);
  except
    on E: Exception do
    begin
      if Assigned(FileStream) then
        FileStream.Free;
      raise TJsonConvertException.Create('读取JSON文件失败: ' + E.Message, 6001);
    end;
  end;

  FileStream.Free;
end;

class function TJsonRecordConverter.JsonFileToRecord<T>(const FilePath: string): T;
begin
  Result := JsonFileToRecord<T>(FilePath, FDefaultOptions);
end;

initialization
  TJsonRecordConverter.Create;

end.

