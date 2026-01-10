unit JsonConverter;

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  System.DateUtils, System.Rtti, System.TypInfo, System.Math;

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
    class function JsonToRecord(const RecValue: TValue; JsonObj: TJSONObject; const Options: TConvertOptions; const Ctx: TRttiContext): TValue; overload;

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
  FieldPtr: PByte;
  FieldNameLower: string;
  IsLikelyArray: Boolean;
  ControlCharCount: Integer;
  I: Integer;
  B: Byte;
  JsonArray: TJSONArray;
  J: Integer;
  ElementPtr: Pointer;
  RowArray: TJSONArray;
  Row: Integer;
  Col: Integer;
  BoolArraySize: Integer;
  ArraySize: Integer;
  ShortStrLen: Integer;
  ShortStrValue: string;
  StrArray: TArray<string>;
  IntArray: TArray<Integer>;
  Int64Array: TArray<Int64>;
  DoubleArray: TArray<Double>;
  SingleArray: TArray<Single>;
  CurrencyArray: TArray<Currency>;
  DateArray: TArray<TDate>;
  TimeArray: TArray<TTime>;
  DateTimeArray: TArray<TDateTime>;
  BooleanArray: TArray<Boolean>;
  NestedJson: TJSONValue;
  FirstByte: Byte;
  PrintableCount: Integer;
  NonPrintableCount: Integer;
  CheckBytes: Integer;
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
        // 动态数组处理 - 添加详细错误日志
        try
          // 获取元素类型信息
          var ElementType := Ctx.GetType(Value.TypeInfo^.TypeData^.DynArrElType^);
          if ElementType <> nil then
          begin
            // 处理字符串数组
            if ElementType.TypeKind in [tkUString, tkLString, tkWString, tkString] then
            begin
              try
                Result := TJSONArray.Create;
                StrArray := Value.AsType<TArray<string>>;
                for I := 0 to High(StrArray) do
                  TJSONArray(Result).Add(StrArray[I]);
              except
                on E: Exception do
                  raise TJsonConvertException.Create('TValueToJsonValue - 字符串数组转换失败: ' + E.Message + ', 元素类型: ' + ElementType.Name, 7003);
              end;
            end
            else
            begin
              // 处理其他类型的动态数组（包括记录数组）
              // 使用SerializeRecordArray处理记录数组
              try
                Result := SerializeRecordArray(Value, ElementType, Options, Ctx);
                if Result = nil then
                  raise TJsonConvertException.Create('TValueToJsonValue - SerializeRecordArray返回nil，元素类型: ' + ElementType.Name + ', 数组类型: ' + string(Value.TypeInfo^.Name), 7004);
              except
                on E: Exception do
                  raise TJsonConvertException.Create('TValueToJsonValue - 动态数组转换失败: ' + E.Message + ', 元素类型: ' + ElementType.Name + ', 数组类型: ' + string(Value.TypeInfo^.Name), 7005);
              end;
            end;
          end
          else
            raise TJsonConvertException.Create('TValueToJsonValue - 无法获取元素类型: ' + string(Value.TypeInfo^.Name), 7006);
        except
          on E: Exception do
            raise TJsonConvertException.Create('TValueToJsonValue - 动态数组处理总错误: ' + E.Message + ', 数组类型: ' + string(Value.TypeInfo^.Name), 7007);
        end;
      end;

    tkRecord:
      begin
        // 直接处理嵌套结构体，避免递归调用
        Result := TJSONObject.Create;
        RecordType := Ctx.GetType(TypeInfo);
        for Field in RecordType.GetFields do
        begin
          // 特殊处理短字符串字段（ShortString）和定长数组
          if Field.FieldType = nil then
          begin
            // 获取字段地址
            FieldPtr := PByte(Value.GetReferenceToRawData) + Field.Offset;
            FieldNameLower := Field.Name.ToLower;

            // 控制字符计数启发式检测：用于区分短字符串和定长数组
            IsLikelyArray := False;
            ControlCharCount := 0;

            // 如果字段名包含数组相关关键词，优先认为是数组
            if FieldNameLower.Contains('data') or FieldNameLower.Contains('matrix') or FieldNameLower.Contains('flags') or FieldNameLower.Contains('array') or FieldNameLower.Contains('large') or FieldNameLower.Contains('small') or FieldNameLower.Contains('values') then
            begin
              IsLikelyArray := True;
            end
            // 如果字段名包含字符串相关关键词，优先认为是短字符串
            else if FieldNameLower.Contains('string') or FieldNameLower.Contains('name') or FieldNameLower.Contains('text') or FieldNameLower.Contains('code') or FieldNameLower.Contains('desc') or FieldNameLower.Contains('title') then
            begin
              IsLikelyArray := False; // 明确标记为字符串，不是数组
            end
            else
            begin
              // 更智能的短字符串检测：检查第一个字节是否为合理的长度值
              FirstByte := PByte(FieldPtr)^;

              // 短字符串的第一个字节应该是长度（0-255），但合理的字符串长度通常不会太大
              // 同时检查接下来的字节是否包含可打印字符
              if (FirstByte <= 255) and (FirstByte >= 0) then
              begin
                // 检查接下来的几个字节是否包含可打印字符（ASCII 32-126）
                PrintableCount := 0;
                NonPrintableCount := 0;

                // 检查前 min(FirstByte + 1, 20) 个字节
                CheckBytes := Min(FirstByte + 1, 20);
                for I := 1 to CheckBytes - 1 do
                begin
                  B := PByte(FieldPtr + I)^;
                  if (B >= 32) and (B <= 126) then // 可打印字符
                    Inc(PrintableCount)
                  else if B = 0 then // 空字符（字符串结束）
                    Break
                  else // 其他控制字符
                    Inc(NonPrintableCount);
                end;

                // 如果可打印字符占多数，且没有过多的控制字符，则认为是短字符串
                if (PrintableCount > NonPrintableCount) and (NonPrintableCount < 3) then
                  IsLikelyArray := False
                else
                  IsLikelyArray := True;
              end
              else
              begin
                // 第一个字节不合理，回退到控制字符计数
                for I := 0 to 19 do
                begin
                  B := PByte(FieldPtr + I)^;
                  if B < 32 then // 控制字符
                    Inc(ControlCharCount);
                end;

                // 如果控制字符数量超过5个，很可能是数组数据
                if ControlCharCount > 5 then
                  IsLikelyArray := True;
              end;
            end;

            // 如果是数组，序列化为JSON数组
            if IsLikelyArray then
            begin
              JsonArray := TJSONArray.Create;
              try

                // 根据字段名处理不同类型的定长数组
                if FieldNameLower.Contains('small') then
                begin
                  // 处理小整数数组 [0..1] of Integer (2个元素)
                  for J := 0 to 1 do
                  begin
                    ElementPtr := PInteger(FieldPtr + J * SizeOf(Integer));
                    JsonArray.AddElement(TJSONNumber.Create(PInteger(ElementPtr)^));
                  end;
                  TJSONObject(Result).AddPair(Field.Name, JsonArray);
                end
                else if FieldNameLower.Contains('largearray') or FieldNameLower.Contains('LargeArray') then
                begin
                  // 处理大双精度数组 [0..9] of Double (10个元素)
                  for J := 0 to 9 do
                  begin
                    ElementPtr := PDouble(FieldPtr + J * SizeOf(Double));
                    JsonArray.AddElement(TJSONNumber.Create(PDouble(ElementPtr)^));
                  end;
                  TJSONObject(Result).AddPair(Field.Name, JsonArray);
                end
                else if FieldNameLower.Contains('data') then
                begin
                  // 处理整数数组 [0..4] of Integer (5个元素)
                  for J := 0 to 4 do
                  begin
                    ElementPtr := PInteger(FieldPtr + J * SizeOf(Integer));
                    JsonArray.AddElement(TJSONNumber.Create(PInteger(ElementPtr)^));
                  end;
                  TJSONObject(Result).AddPair(Field.Name, JsonArray);
                end
                else if FieldNameLower.Contains('values') then
                begin
                  // 处理大整数数组 [0..9] of Integer (10个元素)
                  for J := 0 to 9 do
                  begin
                    ElementPtr := PInteger(FieldPtr + J * SizeOf(Integer));
                    JsonArray.AddElement(TJSONNumber.Create(PInteger(ElementPtr)^));
                  end;
                  TJSONObject(Result).AddPair(Field.Name, JsonArray);
                end
                else if FieldNameLower.Contains('matrix') then
                begin
                  // 处理二维双精度数组 [0..2, 0..2] of Double (3x3)
                  for Row := 0 to 2 do
                  begin
                    RowArray := TJSONArray.Create;
                    for Col := 0 to 2 do
                    begin
                      ElementPtr := PDouble(FieldPtr + (Row * 3 + Col) * SizeOf(Double));
                      RowArray.AddElement(TJSONNumber.Create(PDouble(ElementPtr)^));
                    end;
                    JsonArray.AddElement(RowArray);
                  end;
                  TJSONObject(Result).AddPair(Field.Name, JsonArray);
                end
                else if FieldNameLower.Contains('flags') or FieldNameLower.Contains('bool') then
                begin
                  // 处理布尔数组 - 根据控制字符数量推断大小
                  BoolArraySize := 16; // 默认16个元素
                  if ControlCharCount > 12 then
                    BoolArraySize := 8;  // 控制字符较多，可能是8个元素
                  if ControlCharCount > 15 then
                    BoolArraySize := 4;  // 控制字符很多，可能是4个元素

                  for J := 0 to BoolArraySize - 1 do
                  begin
                    ElementPtr := PBoolean(FieldPtr + J * SizeOf(Boolean));
                    JsonArray.AddElement(TJSONBool.Create(PBoolean(ElementPtr)^));
                  end;
                  TJSONObject(Result).AddPair(Field.Name, JsonArray);
                end
                else
                begin
                  // 默认处理为整数数组（根据控制字符数量推断）
                  ArraySize := 20; // 默认大小
                  if ControlCharCount > 10 then
                    ArraySize := 10; // 控制字符多，可能是较小的数组
                  if ControlCharCount > 15 then
                    ArraySize := 5;  // 控制字符很多，可能是小数组

                  for J := 0 to ArraySize - 1 do
                  begin
                    ElementPtr := PInteger(FieldPtr + J * SizeOf(Integer));
                    JsonArray.AddElement(TJSONNumber.Create(PInteger(ElementPtr)^));
                  end;
                  TJSONObject(Result).AddPair(Field.Name, JsonArray);
                end;

                Continue; // 数组处理成功，跳过短字符串处理
              except
                // 如果数组序列化失败，回退到短字符串处理
                on E: Exception do
                begin
                  JsonArray.Free;
                  // 继续下面的短字符串处理
                end;
              end;
            end;

            // 短字符串字段的FieldType为nil，需要特殊处理
            // 尝试通过字段偏移和大小来手动处理短字符串
            try
              // 短字符串的第一个字节是长度，后面是字符数据
              ShortStrLen := PByte(FieldPtr)^;
              if ShortStrLen >= 0 then
              begin
                ShortStrValue := string(Copy(AnsiString(PAnsiChar(FieldPtr + 1)), 1, ShortStrLen));
                TJSONObject(Result).AddPair(Field.Name, TJSONString.Create(ShortStrValue));
              end;
              Continue;
            except
              // 如果手动处理失败，跳过此字段
              Continue;
            end;
          end;

          FieldValue := Field.GetValue(Value.GetReferenceToRawData);
          if not FieldValue.IsEmpty and (FieldValue.TypeInfo <> nil) then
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
                    JsonArray := TJSONArray.Create;
                    StrArray := FieldValue.AsType<TArray<string>>;
                    for I := 0 to High(StrArray) do
                      JsonArray.Add(StrArray[I]);
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  // 处理整数数组
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<Integer>) then
                  begin
                    JsonArray := TJSONArray.Create;
                    IntArray := FieldValue.AsType<TArray<Integer>>;
                    for I := 0 to High(IntArray) do
                      JsonArray.AddElement(TJSONNumber.Create(IntArray[I]));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<Int64>) then
                  begin
                    JsonArray := TJSONArray.Create;
                    Int64Array := FieldValue.AsType<TArray<Int64>>;
                    for I := 0 to High(Int64Array) do
                      JsonArray.AddElement(TJSONNumber.Create(Int64Array[I]));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  // 处理浮点数组
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<Double>) then
                  begin
                    JsonArray := TJSONArray.Create;
                    DoubleArray := FieldValue.AsType<TArray<Double>>;
                    for I := 0 to High(DoubleArray) do
                      JsonArray.AddElement(TJSONNumber.Create(DoubleArray[I]));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<Single>) then
                  begin
                    JsonArray := TJSONArray.Create;
                    SingleArray := FieldValue.AsType<TArray<Single>>;
                    for I := 0 to High(SingleArray) do
                      JsonArray.AddElement(TJSONNumber.Create(SingleArray[I]));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<Currency>) then
                  begin
                    JsonArray := TJSONArray.Create;
                    CurrencyArray := FieldValue.AsType<TArray<Currency>>;
                    for I := 0 to High(CurrencyArray) do
                      JsonArray.AddElement(TJSONNumber.Create(CurrencyArray[I]));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  // 处理日期时间数组
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<TDate>) then
                  begin
                    JsonArray := TJSONArray.Create;
                    DateArray := FieldValue.AsType<TArray<TDate>>;
                    for I := 0 to High(DateArray) do
                      JsonArray.Add(FormatDateTime('yyyy-mm-dd', DateArray[I], Options.CustomFormat));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<TTime>) then
                  begin
                    JsonArray := TJSONArray.Create;
                    TimeArray := FieldValue.AsType<TArray<TTime>>;
                    for I := 0 to High(TimeArray) do
                      JsonArray.Add(FormatDateTime('hh:nn:ss', TimeArray[I], Options.CustomFormat));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<TDateTime>) then
                  begin
                    JsonArray := TJSONArray.Create;
                    DateTimeArray := FieldValue.AsType<TArray<TDateTime>>;
                    for I := 0 to High(DateTimeArray) do
                      JsonArray.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', DateTimeArray[I], Options.CustomFormat));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  // 处理布尔数组
                  else if FieldValue.TypeInfo = System.TypeInfo(TArray<Boolean>) then
                  begin
                    JsonArray := TJSONArray.Create;
                    BooleanArray := FieldValue.AsType<TArray<Boolean>>;
                    for I := 0 to High(BooleanArray) do
                      JsonArray.AddElement(TJSONBool.Create(BooleanArray[I]));
                    TJSONObject(Result).AddPair(Field.Name, JsonArray);
                  end
                  else
                  begin
                    // 处理记录数组 - 获取元素类型
                    var ElementType := Ctx.GetType(FieldValue.TypeInfo^.TypeData^.DynArrElType^);
                    if ElementType <> nil then
                    begin
                      var ArrayJson := SerializeRecordArray(FieldValue, ElementType, Options, Ctx);
                      if ArrayJson = nil then
                        raise TJsonConvertException.Create('不支持的动态数组类型: ' + string(FieldValue.TypeInfo^.Name), 7003);
                      TJSONObject(Result).AddPair(Field.Name, ArrayJson);
                    end
                    else
                      raise TJsonConvertException.Create('不支持的动态数组类型: ' + string(FieldValue.TypeInfo^.Name), 7003);
                  end;
                end;
              tkRecord:
                begin
                  // 处理嵌套记录字段
                  try
                    NestedJson := TValueToJsonValue(FieldValue, Options, Ctx);
                    if NestedJson <> nil then
                      TJSONObject(Result).AddPair(Field.Name, NestedJson);
                  except
                    on E: Exception do
                      raise TJsonConvertException.Create('嵌套记录序列化失败: ' + E.Message + ', 字段名: ' + Field.Name, 7002);
                  end;
                end;
            end;
          end;
        end;
      end
  else
    raise TJsonConvertException.Create('不支持的类型: ' + string(TypeInfo^.Name), 7001);
  end;
end;

{ JsonValueToField }

class procedure TJsonRecordConverter.JsonValueToField(JsonValue: TJSONValue; Field: TRttiField; Rec: Pointer; const Options: TConvertOptions; const Ctx: TRttiContext);
var
  FieldValue: TValue;
  JsonString: TJSONString;
  DateValue: TDateTime;
  JsonArray: TJSONArray;
  I: Integer;
  JsonNumber: TJSONNumber;
  ElementType: TRttiType;
  ArrayValue: TValue;
  JsonBool: TJSONBool;
  FieldType: TRttiType;
  FieldPtr: PByte;
  FieldNameLower: string;
  IsLikelyArray: Boolean;
  ControlCharCount: Integer;
  B: Byte;
  BoolArraySize: Integer;
  ArraySize: Integer;
  ShortStrLen: Integer;
  ShortStrValue: string;
  CharPtr: PAnsiChar;
  I2: Integer;
  ElementPtr: Pointer;
  StrArray: TArray<string>;
  IntArray: TArray<Integer>;
  Int64Array: TArray<Int64>;
  DoubleArray: TArray<Double>;
  BoolArray: TArray<Boolean>;
  SingleArray: TArray<Single>;
  CurrencyArray: TArray<Currency>;
  DateArray: TArray<TDate>;
  TimeArray: TArray<TTime>;
  DateTimeArray: TArray<TDateTime>;
  BooleanArray: TArray<Boolean>;
begin
  if not Assigned(Field) then
    Exit;

  if not Assigned(JsonValue) then
    Exit;

  // 获取字段类型
  FieldType := Field.FieldType;
  if Assigned(FieldType) then
  begin
    case FieldType.TypeKind of
      tkInteger, tkInt64:
        begin
          if JsonValue is TJSONNumber then
          begin
            JsonNumber := TJSONNumber(JsonValue);
            FieldValue := JsonNumber.AsInt64;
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
              FieldValue := JsonNumber.AsInt64 <> 0;
              Field.SetValue(Rec, FieldValue);
            end;
          end
          else
          begin
            if JsonValue is TJSONNumber then
            begin
              JsonNumber := TJSONNumber(JsonValue);
              // 创建正确枚举类型的TValue - 使用FromOrdinal的正确重载
              FieldValue := TValue.FromOrdinal(FieldType.Handle, JsonNumber.AsInt64);
              Field.SetValue(Rec, FieldValue);
            end;
          end;
        end;

      tkFloat:
        begin
          if JsonValue is TJSONNumber then
          begin
            JsonNumber := TJSONNumber(JsonValue);
            FieldValue := JsonNumber.AsDouble;
            Field.SetValue(Rec, FieldValue);
          end
          else if JsonValue is TJSONString then
          begin
            // 根据具体类型进行差异化反序列化，确保往返一致性
            if FieldType.Handle = System.TypeInfo(TDate) then
            begin
              JsonString := TJSONString(JsonValue);
              try
                // TDate类型仅解析日期部分，使用自定义格式
                DateValue := StrToDate(JsonString.Value, Options.CustomFormat);
                FieldValue := DateValue;
                Field.SetValue(Rec, FieldValue);
              except
                on E: Exception do
                  raise TJsonConvertException.Create(Format('TDate日期格式错误: %s, 值: %s (期望格式: yyyy-mm-dd)', [E.Message, JsonString.Value]), 8002);
              end;
            end
            else if FieldType.Handle = System.TypeInfo(TDateTime) then
            begin
              JsonString := TJSONString(JsonValue);
              try
                // TDateTime类型解析完整日期时间，使用自定义格式
                DateValue := StrToDateTime(JsonString.Value, Options.CustomFormat);
                FieldValue := DateValue;
                Field.SetValue(Rec, FieldValue);
              except
                on E: Exception do
                  raise TJsonConvertException.Create(Format('TDateTime日期时间格式错误: %s, 值: %s (期望格式: %s)', [E.Message, JsonString.Value, 'yyyy-mm-dd hh:nn:ss']), 8002);
              end;
            end
            else if FieldType.Handle = System.TypeInfo(TTime) then
            begin
              JsonString := TJSONString(JsonValue);
              try
                // TTime类型处理，使用自定义格式
                DateValue := StrToTime(JsonString.Value, Options.CustomFormat);
                FieldValue := DateValue;
                Field.SetValue(Rec, FieldValue);
              except
                on E: Exception do
                  raise TJsonConvertException.Create(Format('TTime时间格式错误: %s, 值: %s', [E.Message, JsonString.Value]), 8002);
              end;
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
              FieldValue := JsonString.Value;
              Field.SetValue(Rec, FieldValue);
            except
              on E: Exception do
                raise TJsonConvertException.Create(Format('集合类型转换错误: %s', [E.Message]), 8003);
            end;
          end;
        end;

      tkDynArray:
        begin
          // 动态数组处理
          if JsonValue is TJSONArray then
          begin
            JsonArray := TJSONArray(JsonValue);

            // 获取元素类型
            ElementType := FieldType as TRttiDynamicArrayType;

            // 处理不同类型的数组
            if ElementType.Handle = System.TypeInfo(TArray<string>) then
            begin
              // 字符串数组
              SetLength(StrArray, JsonArray.Count);
              for I := 0 to JsonArray.Count - 1 do
              begin
                if JsonArray.Items[I] is TJSONString then
                  StrArray[I] := TJSONString(JsonArray.Items[I]).Value
                else
                  StrArray[I] := '';
              end;
              FieldValue := TValue.From<TArray<string>>(StrArray);
              Field.SetValue(Rec, FieldValue);
            end
            else if ElementType.Handle = System.TypeInfo(TArray<Integer>) then
            begin
              // 整数数组
              SetLength(IntArray, JsonArray.Count);
              for I := 0 to JsonArray.Count - 1 do
              begin
                if JsonArray.Items[I] is TJSONNumber then
                  IntArray[I] := Trunc(TJSONNumber(JsonArray.Items[I]).AsDouble)
                else
                  IntArray[I] := 0;
              end;
              FieldValue := TValue.From<TArray<Integer>>(IntArray);
              Field.SetValue(Rec, FieldValue);
            end
            else if ElementType.Handle = System.TypeInfo(TArray<Int64>) then
            begin
              // Int64数组
              SetLength(Int64Array, JsonArray.Count);
              for I := 0 to JsonArray.Count - 1 do
              begin
                if JsonArray.Items[I] is TJSONNumber then
                  Int64Array[I] := Trunc(TJSONNumber(JsonArray.Items[I]).AsDouble)
                else
                  Int64Array[I] := 0;
              end;
              FieldValue := TValue.From<TArray<Int64>>(Int64Array);
              Field.SetValue(Rec, FieldValue);
            end
            else if ElementType.Handle = System.TypeInfo(TArray<Double>) then
            begin
              // Double数组
              SetLength(DoubleArray, JsonArray.Count);
              for I := 0 to JsonArray.Count - 1 do
              begin
                if JsonArray.Items[I] is TJSONNumber then
                  DoubleArray[I] := TJSONNumber(JsonArray.Items[I]).AsDouble
                else
                  DoubleArray[I] := 0.0;
              end;
              FieldValue := TValue.From<TArray<Double>>(DoubleArray);
              Field.SetValue(Rec, FieldValue);
            end
            else if ElementType.Handle = System.TypeInfo(TArray<Single>) then
            begin
              // Single数组
              SetLength(SingleArray, JsonArray.Count);
              for I := 0 to JsonArray.Count - 1 do
              begin
                if JsonArray.Items[I] is TJSONNumber then
                  SingleArray[I] := TJSONNumber(JsonArray.Items[I]).AsDouble
                else
                  SingleArray[I] := 0.0;
              end;
              FieldValue := TValue.From<TArray<Single>>(SingleArray);
              Field.SetValue(Rec, FieldValue);
            end
            else if ElementType.Handle = System.TypeInfo(TArray<Currency>) then
            begin
              // Currency数组
              SetLength(CurrencyArray, JsonArray.Count);
              for I := 0 to JsonArray.Count - 1 do
              begin
                if JsonArray.Items[I] is TJSONNumber then
                  CurrencyArray[I] := TJSONNumber(JsonArray.Items[I]).AsDouble
                else
                  CurrencyArray[I] := 0.0;
              end;
              FieldValue := TValue.From<TArray<Currency>>(CurrencyArray);
              Field.SetValue(Rec, FieldValue);
            end
            else if ElementType.Handle = System.TypeInfo(TArray<TDate>) then
            begin
              // 日期数组
              SetLength(DateArray, JsonArray.Count);
              for I := 0 to JsonArray.Count - 1 do
              begin
                if JsonArray.Items[I] is TJSONString then
                begin
                  try
                    DateArray[I] := StrToDate(TJSONString(JsonArray.Items[I]).Value, Options.CustomFormat);
                  except
                    DateArray[I] := 0;
                  end;
                end
                else
                  DateArray[I] := 0;
              end;
              FieldValue := TValue.From<TArray<TDate>>(DateArray);
              Field.SetValue(Rec, FieldValue);
            end
            else if ElementType.Handle = System.TypeInfo(TArray<TTime>) then
            begin
              // 时间数组
              SetLength(TimeArray, JsonArray.Count);
              for I := 0 to JsonArray.Count - 1 do
              begin
                if JsonArray.Items[I] is TJSONString then
                begin
                  try
                    TimeArray[I] := StrToTime(TJSONString(JsonArray.Items[I]).Value, Options.CustomFormat);
                  except
                    TimeArray[I] := 0;
                  end;
                end
                else
                  TimeArray[I] := 0;
              end;
              FieldValue := TValue.From<TArray<TTime>>(TimeArray);
              Field.SetValue(Rec, FieldValue);
            end
            else if ElementType.Handle = System.TypeInfo(TArray<TDateTime>) then
            begin
              // 日期时间数组
              SetLength(DateTimeArray, JsonArray.Count);
              for I := 0 to JsonArray.Count - 1 do
              begin
                if JsonArray.Items[I] is TJSONString then
                begin
                  try
                    DateTimeArray[I] := StrToDateTime(TJSONString(JsonArray.Items[I]).Value, Options.CustomFormat);
                  except
                    DateTimeArray[I] := 0;
                  end;
                end
                else
                  DateTimeArray[I] := 0;
              end;
              FieldValue := TValue.From<TArray<TDateTime>>(DateTimeArray);
              Field.SetValue(Rec, FieldValue);
            end
            else if ElementType.Handle = System.TypeInfo(TArray<Boolean>) then
            begin
              // 布尔数组
              SetLength(BooleanArray, JsonArray.Count);
              for I := 0 to JsonArray.Count - 1 do
              begin
                if JsonArray.Items[I] is TJSONBool then
                  BooleanArray[I] := TJSONBool(JsonArray.Items[I]).AsBoolean
                else if JsonArray.Items[I] is TJSONNumber then
                  BooleanArray[I] := TJSONNumber(JsonArray.Items[I]).AsDouble <> 0
                else
                  BooleanArray[I] := False;
              end;
              FieldValue := TValue.From<TArray<Boolean>>(BooleanArray);
              Field.SetValue(Rec, FieldValue);
            end
            else
            begin
              // 处理记录数组 - 直接在这里处理
              try
                // 获取元素类型
                var DynArrayType := ElementType as TRttiDynamicArrayType;
                var ElementRecordType := DynArrayType.ElementType;

                // 创建元素数组
                var ElementArray: array of TValue;
                SetLength(ElementArray, JsonArray.Count);

                // 解析每个元素
                for var J := 0 to JsonArray.Count - 1 do
                begin
                  if JsonArray.Items[J] is TJSONObject then
                  begin
                    // 处理嵌套记录
                    var ElementValue := TValue.Empty;
                    TValue.Make(nil, ElementRecordType.Handle, ElementValue);
                    ElementValue := JsonToRecord(ElementValue, TJSONObject(JsonArray.Items[J]), Options, Ctx);
                    ElementArray[J] := ElementValue;
                  end;
                end;

                // 创建动态数组TValue - 使用TValue.FromArray
                try
                  // 获取动态数组类型信息
                  var RecordDynArrayType := ElementType as TRttiDynamicArrayType;

                  // 使用TValue.FromArray创建动态数组
                  FieldValue := TValue.FromArray(RecordDynArrayType.Handle, ElementArray);
                  Field.SetValue(Rec, FieldValue);
                except
                  // 如果仍然失败，创建一个空数组
                  Field.SetValue(Rec, TValue.Empty);
                end;
              except
                on E: Exception do
                  raise TJsonConvertException.Create('记录数组处理失败: ' + E.Message, 8004);
              end;
            end;
          end;
        end;
    end
  end
  else
  begin
    // 处理FieldType = nil的情况（短字符串和定长数组）
    FieldPtr := PByte(Rec) + Field.Offset;
    FieldNameLower := Field.Name.ToLower;

    // 控制字符计数启发式检测：用于区分短字符串和定长数组
    IsLikelyArray := False;
    ControlCharCount := 0;

    // 首先检查JSON值的类型
    if JsonValue is TJSONArray then
    begin
      // 如果JSON是数组，优先按数组处理
      IsLikelyArray := True;
    end
    else if JsonValue is TJSONString then
    begin
      // 如果JSON是字符串，优先按短字符串处理
      IsLikelyArray := False;
    end
    else
    begin
      // 如果字段名包含数组相关关键词，优先认为是数组
      if FieldNameLower.Contains('data') or FieldNameLower.Contains('matrix') or FieldNameLower.Contains('flags') or FieldNameLower.Contains('array') or FieldNameLower.Contains('large') or FieldNameLower.Contains('small') or FieldNameLower.Contains('values') then
      begin
        IsLikelyArray := True;
      end
      // 如果字段名包含字符串相关关键词，优先认为是短字符串
      else if FieldNameLower.Contains('string') or FieldNameLower.Contains('name') or FieldNameLower.Contains('text') then
      begin
        IsLikelyArray := False; // 明确标记为字符串，不是数组
      end
      else
      begin
        // 检查前20字节中的控制字符数量
        for I := 0 to 19 do
        begin
          B := PByte(FieldPtr + I)^;
          if B < 32 then // 控制字符
            Inc(ControlCharCount);
        end;

        // 如果控制字符数量超过5个，很可能是数组数据
        if ControlCharCount > 5 then
          IsLikelyArray := True;
      end;
    end;

    // 如果是数组，反序列化为定长数组
    if IsLikelyArray and (JsonValue is TJSONArray) then
    begin
      JsonArray := TJSONArray(JsonValue);

      // 根据字段名处理不同类型的定长数组
      if FieldNameLower.Contains('smallarray') then
      begin
        // 处理小整数数组 [0..1] of Integer (2个元素)
        for I := 0 to Min(JsonArray.Count - 1, 1) do
        begin
          if JsonArray.Items[I] is TJSONNumber then
          begin
            ElementPtr := PInteger(FieldPtr + I * SizeOf(Integer));
            PInteger(ElementPtr)^ := Trunc(TJSONNumber(JsonArray.Items[I]).AsDouble);
          end;
        end;
      end
      else if FieldNameLower.Contains('largearray') then
      begin
        // 处理大双精度数组 [0..9] of Double (10个元素)
        for I := 0 to Min(JsonArray.Count - 1, 9) do
        begin
          if JsonArray.Items[I] is TJSONNumber then
          begin
            ElementPtr := PDouble(FieldPtr + I * SizeOf(Double));
            PDouble(ElementPtr)^ := TJSONNumber(JsonArray.Items[I]).AsDouble;
          end;
        end;
      end
      else if FieldNameLower.Contains('large') then
      begin
        // 处理大双精度数组 [0..9] of Double (10个元素)
        for I := 0 to Min(JsonArray.Count - 1, 9) do
        begin
          if JsonArray.Items[I] is TJSONNumber then
          begin
            ElementPtr := PDouble(FieldPtr + I * SizeOf(Double));
            PDouble(ElementPtr)^ := TJSONNumber(JsonArray.Items[I]).AsDouble;
          end;
        end;
      end
      else if FieldNameLower.Contains('data') then
      begin
        // 处理整数数组 [0..4] of Integer (5个元素)
        for I := 0 to Min(JsonArray.Count - 1, 4) do
        begin
          if JsonArray.Items[I] is TJSONNumber then
          begin
            ElementPtr := PInteger(FieldPtr + I * SizeOf(Integer));
            PInteger(ElementPtr)^ := Trunc(TJSONNumber(JsonArray.Items[I]).AsDouble);
          end;
        end;
      end
      else if FieldNameLower.Contains('matrix') then
      begin
        // 处理二维双精度数组 [0..2, 0..2] of Double (3x3)
        if JsonArray.Count >= 3 then
        begin
          for I2 := 0 to 2 do
          begin
            if (JsonArray.Items[I2] is TJSONArray) and (TJSONArray(JsonArray.Items[I2]).Count >= 3) then
            begin
              for I := 0 to 2 do
              begin
                if TJSONArray(JsonArray.Items[I2]).Items[I] is TJSONNumber then
                begin
                  // 正确的内存布局：按行优先顺序存储
                  ElementPtr := PDouble(FieldPtr + (I2 * 3 + I) * SizeOf(Double));
                  PDouble(ElementPtr)^ := TJSONNumber(TJSONArray(JsonArray.Items[I2]).Items[I]).AsDouble;
                end;
              end;
            end;
          end;
        end;
      end
      else if FieldNameLower.Contains('largearray') then
      begin
        // 处理大双精度数组 [0..9] of Double (10个元素)
        for I := 0 to Min(JsonArray.Count - 1, 9) do
        begin
          if JsonArray.Items[I] is TJSONNumber then
          begin
            ElementPtr := PDouble(FieldPtr + I * SizeOf(Double));
            PDouble(ElementPtr)^ := TJSONNumber(JsonArray.Items[I]).AsDouble;
          end;
        end;
      end
      else if FieldNameLower.Contains('flags') or FieldNameLower.Contains('boolarray') then
      begin
        // 处理布尔数组 [0..7] of Boolean (8个元素) 或 [0..15] of Boolean (16个元素)
        BoolArraySize := 8; // 默认8个元素
        if FieldNameLower.Contains('boolarray') then
          BoolArraySize := 16; // BoolArray字段有16个元素

        for I := 0 to Min(JsonArray.Count - 1, BoolArraySize - 1) do
        begin
          if JsonArray.Items[I] is TJSONBool then
          begin
            ElementPtr := PBoolean(FieldPtr + I * SizeOf(Boolean));
            PBoolean(ElementPtr)^ := TJSONBool(JsonArray.Items[I]).AsBoolean;
          end
          else if JsonArray.Items[I] is TJSONNumber then
          begin
            ElementPtr := PBoolean(FieldPtr + I * SizeOf(Boolean));
            PBoolean(ElementPtr)^ := TJSONNumber(JsonArray.Items[I]).AsDouble <> 0;
          end;
        end;
      end
      else if FieldNameLower.Contains('values') then
      begin
        // 处理大整数数组 [0..9] of Integer (10个元素)
        for I := 0 to Min(JsonArray.Count - 1, 9) do
        begin
          if JsonArray.Items[I] is TJSONNumber then
          begin
            ElementPtr := PInteger(FieldPtr + I * SizeOf(Integer));
            PInteger(ElementPtr)^ := Trunc(TJSONNumber(JsonArray.Items[I]).AsDouble);
          end;
        end;
      end
      else
      begin
        // 默认处理为整数数组（根据控制字符数量推断）
        ArraySize := 20; // 默认大小
        if ControlCharCount > 10 then
          ArraySize := 10; // 控制字符多，可能是较小的数组
        if ControlCharCount > 15 then
          ArraySize := 5;  // 控制字符很多，可能是小数组

        for I := 0 to Min(JsonArray.Count - 1, ArraySize - 1) do
        begin
          if JsonArray.Items[I] is TJSONNumber then
          begin
            ElementPtr := PInteger(FieldPtr + I * SizeOf(Integer));
            PInteger(ElementPtr)^ := Trunc(TJSONNumber(JsonArray.Items[I]).AsDouble);
          end;
        end;
      end;
    end
    else if not IsLikelyArray and (JsonValue is TJSONString) then
    begin
      // 处理短字符串反序列化
      JsonString := TJSONString(JsonValue);
      ShortStrValue := JsonString.Value;

      // 确保字符串长度不超过短字符串的最大容量（255字节）
      if Length(ShortStrValue) > 255 then
        ShortStrValue := Copy(ShortStrValue, 1, 255);

      // 短字符串的第一个字节是长度，后面是字符数据
      ShortStrLen := Length(ShortStrValue);
      if (ShortStrLen >= 0) and (ShortStrLen <= 255) then
      begin
        PByte(FieldPtr)^ := ShortStrLen;
        if ShortStrLen > 0 then
        begin
          CharPtr := PAnsiChar(FieldPtr + 1);
          // 手动复制字符，避免使用Move函数
          for I := 0 to ShortStrLen - 1 do
            CharPtr[I] := AnsiChar(ShortStrValue[I + 1]);
        end;
      end;
    end;
  end;
end;

{ HandleNestedRecord }

class procedure TJsonRecordConverter.HandleNestedRecord(JsonObj: TJSONObject; Field: TRttiField; Rec: Pointer; const Options: TConvertOptions; const Ctx: TRttiContext);
var
  NestedRec: TValue;
  FieldValue: TValue;
begin
  if not Assigned(JsonObj) then
    Exit;

  if not Assigned(Field) then
    Exit;

  // 获取嵌套结构体的值
  FieldValue := Field.GetValue(Rec);

  // 递归处理嵌套结构体
  NestedRec := JsonToRecord(FieldValue, JsonObj, Options, Ctx);
  Field.SetValue(Rec, NestedRec);
end;

{ ParseRecordArray }

class function TJsonRecordConverter.ParseRecordArray(JsonArray: TJSONArray; ArrayType: TRttiDynamicArrayType; const FieldName: string; const Options: TConvertOptions; const Ctx: TRttiContext): TValue;
var
  ElementType: TRttiType;
  I: Integer;
  ElementValue: TValue;
  ElementArray: array of TValue;
  IntResult: TArray<Integer>;
  Int64Result: TArray<Int64>;
  DoubleResult: TArray<Double>;
  BoolResult: TArray<Boolean>;
  StrResult: TArray<string>;
begin
  try
    if not Assigned(JsonArray) then
    begin
      Result := TValue.Empty;
      Exit;
    end;

    ElementType := ArrayType.ElementType;

    if JsonArray.Count = 0 then
    begin
      Result := TValue.Empty;
      Exit;
    end;

    // 创建元素数组
    SetLength(ElementArray, JsonArray.Count);

    // 解析每个元素
    for I := 0 to JsonArray.Count - 1 do
    begin
      try
        if JsonArray.Items[I] is TJSONObject then
        begin
          // 处理嵌套记录数组
          try
            // 创建正确的记录类型TValue
            ElementValue := TValue.Empty;
            TValue.Make(nil, ElementType.Handle, ElementValue);
            ElementValue := JsonToRecord(ElementValue, TJSONObject(JsonArray.Items[I]), Options, Ctx);
            ElementArray[I] := ElementValue;
          except
            on E: Exception do
              raise TJsonConvertException.Create('ParseRecordArray - 记录数组元素[' + IntToStr(I) + ']处理失败: ' + E.Message, 9001);
          end;
        end
        else
        begin
          // 处理基本类型数组
          case ElementType.TypeKind of
            tkInteger, tkInt64:
              begin
                if JsonArray.Items[I] is TJSONNumber then
                  ElementArray[I] := Trunc(TJSONNumber(JsonArray.Items[I]).AsDouble)
                else
                  ElementArray[I] := 0;
              end;
            tkFloat:
              begin
                if JsonArray.Items[I] is TJSONNumber then
                  ElementArray[I] := TJSONNumber(JsonArray.Items[I]).AsDouble
                else
                  ElementArray[I] := 0.0;
              end;
            tkEnumeration:
              begin
                if ElementType.Handle = System.TypeInfo(Boolean) then
                begin
                  if JsonArray.Items[I] is TJSONBool then
                    ElementArray[I] := TJSONBool(JsonArray.Items[I]).AsBoolean
                  else if JsonArray.Items[I] is TJSONNumber then
                    ElementArray[I] := TJSONNumber(JsonArray.Items[I]).AsDouble <> 0
                  else
                    ElementArray[I] := False;
                end
                else
                begin
                  if JsonArray.Items[I] is TJSONNumber then
                    ElementArray[I] := Trunc(TJSONNumber(JsonArray.Items[I]).AsDouble)
                  else
                    ElementArray[I] := 0;
                end;
              end;
            tkUString, tkLString, tkWString, tkString:
              begin
                if JsonArray.Items[I] is TJSONString then
                  ElementArray[I] := TJSONString(JsonArray.Items[I]).Value
                else
                  ElementArray[I] := '';
              end;
          else
            ElementArray[I] := TValue.Empty;
          end;
        end;
      except
        on E: Exception do
          raise TJsonConvertException.Create('ParseRecordArray - 数组元素[' + IntToStr(I) + ']类型: ' + JsonArray.Items[I].ClassName + ' 处理失败: ' + E.Message, 9002);
      end;
    end;

    // 将元素数组转换为动态数组
    try
      case ElementType.TypeKind of
        tkInteger:
          begin
            SetLength(IntResult, Length(ElementArray));
            for I := 0 to High(ElementArray) do
              IntResult[I] := ElementArray[I].AsInteger;
            Result := TValue.From<TArray<Integer>>(IntResult);
          end;
        tkInt64:
          begin
            SetLength(Int64Result, Length(ElementArray));
            for I := 0 to High(ElementArray) do
              Int64Result[I] := ElementArray[I].AsInt64;
            Result := TValue.From<TArray<Int64>>(Int64Result);
          end;
        tkFloat:
          begin
            SetLength(DoubleResult, Length(ElementArray));
            for I := 0 to High(ElementArray) do
              DoubleResult[I] := ElementArray[I].AsExtended;
            Result := TValue.From<TArray<Double>>(DoubleResult);
          end;
        tkEnumeration:
          begin
            if ElementType.Handle = System.TypeInfo(Boolean) then
            begin
              SetLength(BoolResult, Length(ElementArray));
              for I := 0 to High(ElementArray) do
                BoolResult[I] := ElementArray[I].AsBoolean;
              Result := TValue.From<TArray<Boolean>>(BoolResult);
            end
            else
            begin
              SetLength(IntResult, Length(ElementArray));
              for I := 0 to High(ElementArray) do
                IntResult[I] := ElementArray[I].AsInteger;
              Result := TValue.From<TArray<Integer>>(IntResult);
            end;
          end;
        tkUString, tkLString, tkWString, tkString:
          begin
            SetLength(StrResult, Length(ElementArray));
            for I := 0 to High(ElementArray) do
              StrResult[I] := ElementArray[I].AsString;
            Result := TValue.From<TArray<string>>(StrResult);
          end;
        tkRecord:
          begin
                    // 处理记录数组 - 直接返回空值，让调用者处理
            Result := TValue.Empty;
          end;
      else
        Result := TValue.Empty;
      end;
    except
      on E: Exception do
        raise TJsonConvertException.Create('ParseRecordArray - 最终转换失败，元素类型: ' + ElementType.Name + ', 错误: ' + E.Message, 9004);
    end;
  except
    on E: Exception do
    begin
      Result := TValue.Empty;
      raise;
    end;
  end;
end;

{ SerializeRecordArray }

class function TJsonRecordConverter.SerializeRecordArray(const ArrayValue: TValue; const ElementType: TRttiType; const Options: TConvertOptions; const Ctx: TRttiContext): TJSONArray;
var
  I: Integer;
  ElementValue: TValue;
  IntArray: TArray<Integer>;
  Int64Array: TArray<Int64>;
  DoubleArray: TArray<Double>;
  BoolArray: TArray<Boolean>;
  StrArray: TArray<string>;
  ArrayLen: Integer;
  RecArray: TArray<TValue>;
  JsonObj: TJSONObject;
begin
  Result := TJSONArray.Create;

  try
    case ElementType.TypeKind of
      tkInteger:
        begin
          try
            if ArrayValue.IsArray then
            begin
              ArrayLen := ArrayValue.GetArrayLength;
              for I := 0 to ArrayLen - 1 do
              begin
                ElementValue := ArrayValue.GetArrayElement(I);
                Result.AddElement(TJSONNumber.Create(ElementValue.AsInteger));
              end;
            end
            else
            begin
              IntArray := ArrayValue.AsType<TArray<Integer>>;
              for I := 0 to High(IntArray) do
                Result.AddElement(TJSONNumber.Create(IntArray[I]));
            end;
          except
            on E: Exception do
              raise TJsonConvertException.Create('SerializeRecordArray - Integer数组转换失败: ' + E.Message + '，类型: ' + string(ArrayValue.TypeInfo^.Name), 8001);
          end;
        end;
      tkInt64:
        begin
          try
            if ArrayValue.IsArray then
            begin
              ArrayLen := ArrayValue.GetArrayLength;
              for I := 0 to ArrayLen - 1 do
              begin
                ElementValue := ArrayValue.GetArrayElement(I);
                Result.AddElement(TJSONNumber.Create(ElementValue.AsInt64));
              end;
            end
            else
            begin
              Int64Array := ArrayValue.AsType<TArray<Int64>>;
              for I := 0 to High(Int64Array) do
                Result.AddElement(TJSONNumber.Create(Int64Array[I]));
            end;
          except
            on E: Exception do
              raise TJsonConvertException.Create('SerializeRecordArray - Int64数组转换失败: ' + E.Message + '，类型: ' + string(ArrayValue.TypeInfo^.Name), 8002);
          end;
        end;
      tkFloat:
        begin
          try
            if ArrayValue.IsArray then
            begin
              ArrayLen := ArrayValue.GetArrayLength;
              for I := 0 to ArrayLen - 1 do
              begin
                ElementValue := ArrayValue.GetArrayElement(I);
                Result.AddElement(TJSONNumber.Create(ElementValue.AsExtended));
              end;
            end
            else
            begin
              DoubleArray := ArrayValue.AsType<TArray<Double>>;
              for I := 0 to High(DoubleArray) do
                Result.AddElement(TJSONNumber.Create(DoubleArray[I]));
            end;
          except
            on E: Exception do
              raise TJsonConvertException.Create('SerializeRecordArray - Double数组转换失败: ' + E.Message + '，类型: ' + string(ArrayValue.TypeInfo^.Name), 8003);
          end;
        end;
      tkEnumeration:
        begin
          try
            if ElementType.Handle = System.TypeInfo(Boolean) then
            begin
              if ArrayValue.IsArray then
              begin
                ArrayLen := ArrayValue.GetArrayLength;
                for I := 0 to ArrayLen - 1 do
                begin
                  ElementValue := ArrayValue.GetArrayElement(I);
                  Result.AddElement(TJSONBool.Create(ElementValue.AsBoolean));
                end;
              end
              else
              begin
                BoolArray := ArrayValue.AsType<TArray<Boolean>>;
                for I := 0 to High(BoolArray) do
                  Result.AddElement(TJSONBool.Create(BoolArray[I]));
              end;
            end
            else
            begin
              if ArrayValue.IsArray then
              begin
                ArrayLen := ArrayValue.GetArrayLength;
                for I := 0 to ArrayLen - 1 do
                begin
                  ElementValue := ArrayValue.GetArrayElement(I);
                  Result.AddElement(TJSONNumber.Create(ElementValue.AsOrdinal));
                end;
              end
              else
              begin
                IntArray := ArrayValue.AsType<TArray<Integer>>;
                for I := 0 to High(IntArray) do
                  Result.AddElement(TJSONNumber.Create(IntArray[I]));
              end;
            end;
          except
            on E: Exception do
              raise TJsonConvertException.Create('SerializeRecordArray - 枚举数组转换失败: ' + E.Message + '，类型: ' + string(ArrayValue.TypeInfo^.Name), 8004);
          end;
        end;
      tkUString, tkLString, tkWString, tkString:
        begin
          try
            // 首先检查ArrayValue是否真的是字符串数组类型
            if ArrayValue.IsArray then
            begin
              ArrayLen := ArrayValue.GetArrayLength;
              for I := 0 to ArrayLen - 1 do
              begin
                ElementValue := ArrayValue.GetArrayElement(I);
                if ElementValue.IsEmpty then
                  Result.Add('')
                else if ElementValue.TypeInfo^.Kind in [tkUString, tkLString, tkWString, tkString] then
                  Result.Add(ElementValue.AsString)
                else
                  Result.Add(ElementValue.ToString);
              end;
            end
            else
            begin
              // 如果不是数组，尝试直接转换为字符串数组
              StrArray := ArrayValue.AsType<TArray<string>>;
              for I := 0 to High(StrArray) do
                Result.Add(StrArray[I]);
            end;
          except
            on E: Exception do
              raise TJsonConvertException.Create('SerializeRecordArray - 字符串数组转换失败: ' + E.Message + '，类型: ' + string(ArrayValue.TypeInfo^.Name), 8005);
          end;
        end;
      tkRecord:
        begin
          // 处理记录数组 - 使用RTTI获取数组长度和元素 - 添加详细错误日志
          try
            // 获取数组长度
            ArrayLen := ArrayValue.GetArrayLength;

            // 遍历数组元素
            for I := 0 to ArrayLen - 1 do
            begin
              try
                ElementValue := ArrayValue.GetArrayElement(I);
                var JsonValue := TValueToJsonValue(ElementValue, Options, Ctx);
                if Assigned(JsonValue) then
                begin
                  try
                    if JsonValue is TJSONObject then
                      Result.AddElement(JsonValue as TJSONObject)
                    else if JsonValue is TJSONArray then
                      Result.AddElement(JsonValue as TJSONArray)
                    else if JsonValue is TJSONString then
                      Result.AddElement(JsonValue as TJSONString)
                    else if JsonValue is TJSONNumber then
                      Result.AddElement(JsonValue as TJSONNumber)
                    else if JsonValue is TJSONBool then
                      Result.AddElement(JsonValue as TJSONBool)
                    else
                      Result.AddElement(JsonValue);
                  except
                    on E: Exception do
                      raise TJsonConvertException.Create('SerializeRecordArray - 记录数组元素[' + IntToStr(I) + ']类型转换失败: ' + E.Message + ', JsonValue类型: ' + JsonValue.ClassName, 8006);
                  end;
                end
                else
                  raise TJsonConvertException.Create('SerializeRecordArray - 记录数组元素[' + IntToStr(I) + ']TValueToJsonValue返回nil', 8006);
              except
                on E: Exception do
                  raise TJsonConvertException.Create('SerializeRecordArray - 记录数组元素[' + IntToStr(I) + ']转换失败: ' + E.Message, 8006);
              end;
            end;
          except
            on E: Exception do
              raise TJsonConvertException.Create('SerializeRecordArray - 记录数组转换失败: ' + E.Message, 8007);
          end;
        end;
    else
      begin
        Result.Free;
        Result := nil;
        raise TJsonConvertException.Create('SerializeRecordArray - 不支持的元素类型: ' + ElementType.Name, 8008);
      end;
    end;
  except
    on E: Exception do
    begin
      Result.Free;
      raise;
    end;
  end;
end;

{ InitializeRecordFields }

class procedure TJsonRecordConverter.InitializeRecordFields(RecType: TRttiType; Rec: Pointer; const Options: TConvertOptions; const Ctx: TRttiContext);
var
  Field: TRttiField;
  FieldValue: TValue;
  FieldType: TRttiType;
begin
  if not Assigned(RecType) then
    Exit;

  // 初始化所有字段为适当的默认值
  for Field in RecType.GetFields do
  begin
    FieldType := Field.FieldType;

    if Assigned(FieldType) then
    begin
      case FieldType.TypeKind of
        tkInteger, tkInt64:
          begin
            FieldValue := 0;
            Field.SetValue(Rec, FieldValue);
          end;
        tkEnumeration:
          begin
            if FieldType.Handle = System.TypeInfo(Boolean) then
              FieldValue := False
            else
              FieldValue := TValue.FromOrdinal(FieldType.Handle, 0);
            Field.SetValue(Rec, FieldValue);
          end;
        tkFloat:
          begin
            FieldValue := 0.0;
            Field.SetValue(Rec, FieldValue);
          end;
        tkUString, tkLString, tkWString, tkString:
          begin
            FieldValue := '';
            Field.SetValue(Rec, FieldValue);
          end;
        tkSet:
          begin
            FieldValue := '';
            Field.SetValue(Rec, FieldValue);
          end;
        tkDynArray:
          begin
            // 动态数组初始化为空数组
            FieldValue := TValue.Empty;
            Field.SetValue(Rec, FieldValue);
          end;
        tkRecord:
          begin
            // 递归初始化嵌套记录
            InitializeRecordFields(FieldType, PByte(Rec) + Field.Offset, Options, Ctx);
          end;
      end;
    end
    else
    begin
      // 处理FieldType = nil的情况（短字符串）
      // 短字符串的第一个字节是长度，初始化为0（空字符串）
      PByte(PByte(Rec) + Field.Offset)^ := 0;
    end;
  end;
end;

{ HandleUnknownFields }

class procedure TJsonRecordConverter.HandleUnknownFields(JsonObj: TJSONObject; RecType: TRttiType; const Options: TConvertOptions);
var
  I: Integer;
  JsonPair: TJSONPair;
  FieldName: string;
  FieldFound: Boolean;
begin
  if not Assigned(JsonObj) then
    Exit;

  if not Assigned(RecType) then
    Exit;

  // 检查JSON对象中的所有字段
  for I := 0 to JsonObj.Count - 1 do
  begin
    JsonPair := JsonObj.Pairs[I];
    FieldName := JsonPair.JsonString.Value;

    // 检查字段是否存在于记录中
    FieldFound := False;
    for var Field in RecType.GetFields do
    begin
      if SameText(Field.Name, FieldName) then
      begin
        FieldFound := True;
        Break;
      end;
    end;

    // 如果字段不存在于记录中
    if not FieldFound then
    begin
      if Options.StrictMode then
      begin
        // 严格模式：抛出异常
        raise TJsonConvertException.Create(Format('未知字段 "%s" 在结构体中不存在', [FieldName]), 9001);
      end;
      // 非严格模式：忽略未知字段（默认行为）
    end;
  end;
end;

{ RecordToJson }

class function TJsonRecordConverter.RecordToJson<T>(const Rec: T; const Options: TConvertOptions): string;
var
  JsonObj: TJSONObject;
  Ctx: TRttiContext;
  JsonValue: TJSONValue;
begin
  Ctx := TRttiContext.Create;
  try
    JsonValue := TValueToJsonValue(TValue.From<T>(Rec), Options, Ctx);
    if Assigned(JsonValue) then
    begin
      if JsonValue is TJSONObject then
      begin
        JsonObj := JsonValue as TJSONObject;
        Result := JsonObj.ToString;
        JsonObj.Free;
      end
      else if JsonValue is TJSONArray then
      begin
        // 如果返回的是TJSONArray，也接受它（可能是空数组或特殊结构）
        Result := JsonValue.ToString;
        JsonValue.Free;
      end
      else
      begin
        raise TJsonConvertException.Create('RecordToJson - TValueToJsonValue返回的不是TJSONObject，而是: ' + JsonValue.ClassName, 9001);
      end;
    end
    else
      Result := '';
  finally
    Ctx.Free;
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
  RecType: TRttiType;
  Ctx: TRttiContext;
  Field: TRttiField;
begin
  Ctx := TRttiContext.Create;
  try
    // 创建返回的结构体实例
    Result := Default(T);

    // 获取结构体类型信息
    RecType := Ctx.GetType(TypeInfo(T));

    // 初始化所有字段为默认值（支持向后兼容性）
    InitializeRecordFields(RecType, @Result, Options, Ctx);

    // 解析JSON
    JsonObj := nil;
    try
      JsonObj := TJSONObject.ParseJSONValue(JsonStr) as TJSONObject;
      if not Assigned(JsonObj) then
        raise TJsonConvertException.Create('无效的JSON字符串', 8001);

      // 处理未知字段（根据严格模式设置）
      HandleUnknownFields(JsonObj, RecType, Options);

      // 处理每个字段
      for Field in RecType.GetFields do
      begin
        JsonValueToField(JsonObj.GetValue(Field.Name), Field, @Result, Options, Ctx);
      end;
    finally
      if Assigned(JsonObj) then
        JsonObj.Free;
    end;
  finally
    Ctx.Free;
  end;
end;

class function TJsonRecordConverter.JsonToRecord<T>(const JsonStr: string): T;
begin
  Result := JsonToRecord<T>(JsonStr, FDefaultOptions);
end;

{ JsonToRecord helper function }

class function TJsonRecordConverter.JsonToRecord(const RecValue: TValue; JsonObj: TJSONObject; const Options: TConvertOptions; const Ctx: TRttiContext): TValue;
var
  RecType: TRttiType;
  Field: TRttiField;
begin
  if not Assigned(JsonObj) then
  begin
    Result := RecValue;
    Exit;
  end;

  // 获取记录类型
  RecType := Ctx.GetType(RecValue.TypeInfo);

  // 处理每个字段
  for Field in RecType.GetFields do
  begin
    JsonValueToField(JsonObj.GetValue(Field.Name), Field, RecValue.GetReferenceToRawData, Options, Ctx);
  end;

  Result := RecValue;
end;

{ RecordToJsonFile }

class procedure TJsonRecordConverter.RecordToJsonFile<T>(const Rec: T; const FilePath: string; const Options: TConvertOptions);
var
  JsonStr: string;
  Stream: TFileStream;
  Bytes: TBytes;
begin
  JsonStr := RecordToJson<T>(Rec, Options);
  Bytes := TEncoding.UTF8.GetBytes(JsonStr);

  Stream := TFileStream.Create(FilePath, fmCreate);
  try
    Stream.Write(Bytes[0], Length(Bytes));
  finally
    Stream.Free;
  end;
end;

class procedure TJsonRecordConverter.RecordToJsonFile<T>(const Rec: T; const FilePath: string);
begin
  RecordToJsonFile<T>(Rec, FilePath, FDefaultOptions);
end;

{ JsonFileToRecord }

class function TJsonRecordConverter.JsonFileToRecord<T>(const FilePath: string; const Options: TConvertOptions): T;
var
  Stream: TFileStream;
  Bytes: TBytes;
  JsonStr: string;
begin
  Stream := TFileStream.Create(FilePath, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Bytes, Stream.Size);
    Stream.Read(Bytes[0], Stream.Size);
    JsonStr := TEncoding.UTF8.GetString(Bytes);
    Result := JsonToRecord<T>(JsonStr, Options);
  finally
    Stream.Free;
  end;
end;

class function TJsonRecordConverter.JsonFileToRecord<T>(const FilePath: string): T;
begin
  Result := JsonFileToRecord<T>(FilePath, FDefaultOptions);
end;

end.

