program CompleteJsonConverterTest;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.JSON,
  System.DateUtils,
  JsonConverter in 'JsonConverter.pas';

type
  // 基础枚举类型
  TEmployeeStatus = (esActive, esInactive, esOnLeave, esTerminated);

  TDepartment = (deptIT, deptHR, deptFinance, deptSales, deptMarketing);

  // 地址信息
  TAddress = record
    Street: string;
    City: string;
    State: string;
    ZipCode: string;
    Country: string;
    IsPrimary: Boolean;
  end;

  // 联系方式
  TContactInfo = record
    Email: string;
    Phone: string;
    Mobile: string;
    Fax: string;
    Website: string;
  end;

  // 员工基本信息
  TEmployee = record
    EmployeeID: Integer;
    FirstName: string;
    LastName: string;
    FullName: string;
    DateOfBirth: TDate;
    HireDate: TDateTime;
    Salary: Double;
    HourlyRate: Currency;
    Status: TEmployeeStatus;
    Department: TDepartment;
    IsManager: Boolean;
    ContactInfo: TContactInfo;
    Addresses: array of TAddress;
    Skills: array of string;
    EmergencyContacts: array of record
      Name: string;
      Relationship: string;
      Phone: string;
    end;
    // 新增数组类型测试字段
    PerformanceScores: array of Integer;        // 整数数组
    BonusHistory: array of Double;              // 浮点数组
    WorkDates: array of TDate;                  // 日期数组
    WorkTimes: array of TTime;                  // 时间数组
    AttendanceRecords: array of TDateTime;      // 日期时间数组
    TaskCompletions: array of Boolean;          // 布尔数组
  end;

  // 部门信息
  TDepartmentInfo = record
    DepartmentID: TDepartment;
    DepartmentName: string;
    ManagerID: Integer;
    Budget: Currency;
    EmployeeCount: Integer;
    Active: Boolean;
    CreatedDate: TDateTime;
  end;

  // 公司信息
  TCompany = record
    CompanyID: string;
    CompanyName: string;
    LegalName: string;
    TaxID: string;
    FoundedDate: TDate;
    ContactInfo: TContactInfo;
    Headquarters: TAddress;
    Departments: array of TDepartmentInfo;
    Employees: array of TEmployee;
    BoardMembers: array of record
      Name: string;
      Position: string;
      Since: TDate;
      Email: string;
    end;
    FinancialData: record
      AnnualRevenue: Currency;
      MarketCap: Currency;
      StockPrice: Double;
      Currency: string;
      FiscalYearEnd: TDate;
    end;
    Settings: record
      TimeZone: string;
      Language: string;
      Currency: string;
      DateFormat: string;
      TimeFormat: string;
      Features: array of record
        FeatureName: string;
        Enabled: Boolean;
        Config: string;
      end;
    end;
  end;

  // 测试结果记录
  TTestResult = record
    TestName: string;
    Success: Boolean;
    ErrorMessage: string;
    ExecutionTime: Double;
    DataSize: Integer;
  end;

{ 辅助函数 }

function GenerateTestCompany: TCompany;
begin
  // 公司基本信息
  Result.CompanyID := 'COMP-2024-001';
  Result.CompanyName := '科技创新有限公司';
  Result.LegalName := '科技创新有限公司 (Tech Innovation Co., Ltd.)';
  Result.TaxID := '91110000123456789X';
  Result.FoundedDate := EncodeDate(2010, 3, 15);

  // 联系方式
  Result.ContactInfo.Email := 'info@techinnovation.com';
  Result.ContactInfo.Phone := '+86-10-12345678';
  Result.ContactInfo.Mobile := '+86-13800138000';
  Result.ContactInfo.Fax := '+86-10-87654321';
  Result.ContactInfo.Website := 'https://www.techinnovation.com';

  // 总部地址
  Result.Headquarters.Street := '中关村软件园1号楼';
  Result.Headquarters.City := '北京市';
  Result.Headquarters.State := '海淀区';
  Result.Headquarters.ZipCode := '100085';
  Result.Headquarters.Country := '中国';
  Result.Headquarters.IsPrimary := True;

  // 部门信息
  SetLength(Result.Departments, 5);

  // IT部门
  Result.Departments[0].DepartmentID := deptIT;
  Result.Departments[0].DepartmentName := '信息技术部';
  Result.Departments[0].ManagerID := 1001;
  Result.Departments[0].Budget := 5000000;
  Result.Departments[0].EmployeeCount := 25;
  Result.Departments[0].Active := True;
  Result.Departments[0].CreatedDate := EncodeDateTime(2010, 3, 15, 9, 0, 0, 0);

  // 人力资源部
  Result.Departments[1].DepartmentID := deptHR;
  Result.Departments[1].DepartmentName := '人力资源部';
  Result.Departments[1].ManagerID := 1002;
  Result.Departments[1].Budget := 2000000;
  Result.Departments[1].EmployeeCount := 8;
  Result.Departments[1].Active := True;
  Result.Departments[1].CreatedDate := EncodeDateTime(2010, 4, 1, 9, 0, 0, 0);

  // 财务部
  Result.Departments[2].DepartmentID := deptFinance;
  Result.Departments[2].DepartmentName := '财务部';
  Result.Departments[2].ManagerID := 1003;
  Result.Departments[2].Budget := 1500000;
  Result.Departments[2].EmployeeCount := 6;
  Result.Departments[2].Active := True;
  Result.Departments[2].CreatedDate := EncodeDateTime(2010, 3, 20, 9, 0, 0, 0);

  // 销售部
  Result.Departments[3].DepartmentID := deptSales;
  Result.Departments[3].DepartmentName := '销售部';
  Result.Departments[3].ManagerID := 1004;
  Result.Departments[3].Budget := 3000000;
  Result.Departments[3].EmployeeCount := 15;
  Result.Departments[3].Active := True;
  Result.Departments[3].CreatedDate := EncodeDateTime(2010, 4, 15, 9, 0, 0, 0);

  // 市场部
  Result.Departments[4].DepartmentID := deptMarketing;
  Result.Departments[4].DepartmentName := '市场部';
  Result.Departments[4].ManagerID := 1005;
  Result.Departments[4].Budget := 2500000;
  Result.Departments[4].EmployeeCount := 12;
  Result.Departments[4].Active := True;
  Result.Departments[4].CreatedDate := EncodeDateTime(2010, 5, 1, 9, 0, 0, 0);

  // 员工信息
  SetLength(Result.Employees, 3);

  // 员工1 - 张三
  Result.Employees[0].EmployeeID := 1001;
  Result.Employees[0].FirstName := '三';
  Result.Employees[0].LastName := '张';
  Result.Employees[0].FullName := '张三';
  Result.Employees[0].DateOfBirth := EncodeDate(1985, 6, 15);
  Result.Employees[0].HireDate := EncodeDateTime(2010, 3, 15, 9, 30, 0, 0);
  Result.Employees[0].Salary := 150000;
  Result.Employees[0].HourlyRate := 75.50;
  Result.Employees[0].Status := esActive;
  Result.Employees[0].Department := deptIT;
  Result.Employees[0].IsManager := True;

  // 联系方式
  Result.Employees[0].ContactInfo.Email := 'zhangsan@techinnovation.com';
  Result.Employees[0].ContactInfo.Phone := '+86-10-12345678';
  Result.Employees[0].ContactInfo.Mobile := '+86-13800138001';
  Result.Employees[0].ContactInfo.Fax := '+86-10-87654321';
  Result.Employees[0].ContactInfo.Website := 'https://zhangsan.techinnovation.com';

  // 地址信息
  SetLength(Result.Employees[0].Addresses, 2);
  Result.Employees[0].Addresses[0].Street := '朝阳区建国门外大街1号';
  Result.Employees[0].Addresses[0].City := '北京市';
  Result.Employees[0].Addresses[0].State := '朝阳区';
  Result.Employees[0].Addresses[0].ZipCode := '100020';
  Result.Employees[0].Addresses[0].Country := '中国';
  Result.Employees[0].Addresses[0].IsPrimary := True;

  Result.Employees[0].Addresses[1].Street := '海淀区中关村大街2号';
  Result.Employees[0].Addresses[1].City := '北京市';
  Result.Employees[0].Addresses[1].State := '海淀区';
  Result.Employees[0].Addresses[1].ZipCode := '100080';
  Result.Employees[0].Addresses[1].Country := '中国';
  Result.Employees[0].Addresses[1].IsPrimary := False;

  // 技能
  SetLength(Result.Employees[0].Skills, 5);
  Result.Employees[0].Skills[0] := 'Delphi';
  Result.Employees[0].Skills[1] := 'C++';
  Result.Employees[0].Skills[2] := 'Java';
  Result.Employees[0].Skills[3] := 'Python';
  Result.Employees[0].Skills[4] := 'JavaScript';

  // 紧急联系人
  SetLength(Result.Employees[0].EmergencyContacts, 2);
  Result.Employees[0].EmergencyContacts[0].Name := '张父亲';
  Result.Employees[0].EmergencyContacts[0].Relationship := '父亲';
  Result.Employees[0].EmergencyContacts[0].Phone := '+86-13800138002';

  Result.Employees[0].EmergencyContacts[1].Name := '张母亲';
  Result.Employees[0].EmergencyContacts[1].Relationship := '母亲';
  Result.Employees[0].EmergencyContacts[1].Phone := '+86-13800138003';

  // 新增数组类型测试数据 - 员工1
  // 整数数组 - 绩效评分
  SetLength(Result.Employees[0].PerformanceScores, 4);
  Result.Employees[0].PerformanceScores[0] := 95;
  Result.Employees[0].PerformanceScores[1] := 88;
  Result.Employees[0].PerformanceScores[2] := 92;
  Result.Employees[0].PerformanceScores[3] := 90;

  // 浮点数组 - 奖金历史
  SetLength(Result.Employees[0].BonusHistory, 3);
  Result.Employees[0].BonusHistory[0] := 15000.50;
  Result.Employees[0].BonusHistory[1] := 12000.75;
  Result.Employees[0].BonusHistory[2] := 18000.25;

  // 日期数组 - 工作日期
  SetLength(Result.Employees[0].WorkDates, 5);
  Result.Employees[0].WorkDates[0] := EncodeDate(2024, 1, 15);
  Result.Employees[0].WorkDates[1] := EncodeDate(2024, 2, 20);
  Result.Employees[0].WorkDates[2] := EncodeDate(2024, 3, 10);
  Result.Employees[0].WorkDates[3] := EncodeDate(2024, 4, 5);
  Result.Employees[0].WorkDates[4] := EncodeDate(2024, 5, 12);

  // 时间数组 - 工作时间
  SetLength(Result.Employees[0].WorkTimes, 3);
  Result.Employees[0].WorkTimes[0] := EncodeTime(9, 0, 0, 0);
  Result.Employees[0].WorkTimes[1] := EncodeTime(13, 30, 0, 0);
  Result.Employees[0].WorkTimes[2] := EncodeTime(17, 45, 0, 0);

  // 日期时间数组 - 考勤记录
  SetLength(Result.Employees[0].AttendanceRecords, 3);
  Result.Employees[0].AttendanceRecords[0] := EncodeDateTime(2024, 6, 1, 8, 30, 0, 0);
  Result.Employees[0].AttendanceRecords[1] := EncodeDateTime(2024, 6, 1, 12, 0, 0, 0);
  Result.Employees[0].AttendanceRecords[2] := EncodeDateTime(2024, 6, 1, 18, 15, 0, 0);

  // 枚举数组已移除 - 项目状态

  // 布尔数组 - 任务完成状态
  SetLength(Result.Employees[0].TaskCompletions, 6);
  Result.Employees[0].TaskCompletions[0] := True;
  Result.Employees[0].TaskCompletions[1] := True;
  Result.Employees[0].TaskCompletions[2] := False;
  Result.Employees[0].TaskCompletions[3] := True;
  Result.Employees[0].TaskCompletions[4] := False;
  Result.Employees[0].TaskCompletions[5] := True;

  // 员工2 - 李四
  Result.Employees[1].EmployeeID := 1002;
  Result.Employees[1].FirstName := '四';
  Result.Employees[1].LastName := '李';
  Result.Employees[1].FullName := '李四';
  Result.Employees[1].DateOfBirth := EncodeDate(1988, 9, 20);
  Result.Employees[1].HireDate := EncodeDateTime(2012, 7, 1, 10, 0, 0, 0);
  Result.Employees[1].Salary := 120000;
  Result.Employees[1].HourlyRate := 60.00;
  Result.Employees[1].Status := esActive;
  Result.Employees[1].Department := deptHR;
  Result.Employees[1].IsManager := False;

  Result.Employees[1].ContactInfo.Email := 'lisi@techinnovation.com';
  Result.Employees[1].ContactInfo.Phone := '+86-10-12345679';
  Result.Employees[1].ContactInfo.Mobile := '+86-13800138004';

  SetLength(Result.Employees[1].Addresses, 1);
  Result.Employees[1].Addresses[0].Street := '西城区金融街3号';
  Result.Employees[1].Addresses[0].City := '北京市';
  Result.Employees[1].Addresses[0].State := '西城区';
  Result.Employees[1].Addresses[0].ZipCode := '100032';
  Result.Employees[1].Addresses[0].Country := '中国';
  Result.Employees[1].Addresses[0].IsPrimary := True;

  SetLength(Result.Employees[1].Skills, 3);
  Result.Employees[1].Skills[0] := '人力资源管理';
  Result.Employees[1].Skills[1] := '招聘面试';
  Result.Employees[1].Skills[2] := '员工培训';

  SetLength(Result.Employees[1].EmergencyContacts, 1);
  Result.Employees[1].EmergencyContacts[0].Name := '李配偶';
  Result.Employees[1].EmergencyContacts[0].Relationship := '配偶';
  Result.Employees[1].EmergencyContacts[0].Phone := '+86-13800138005';

  // 新增数组类型测试数据 - 员工2
  // 整数数组 - 绩效评分
  SetLength(Result.Employees[1].PerformanceScores, 3);
  Result.Employees[1].PerformanceScores[0] := 85;
  Result.Employees[1].PerformanceScores[1] := 78;
  Result.Employees[1].PerformanceScores[2] := 82;

  // 浮点数组 - 奖金历史
  SetLength(Result.Employees[1].BonusHistory, 2);
  Result.Employees[1].BonusHistory[0] := 8000.25;
  Result.Employees[1].BonusHistory[1] := 9500.50;

  // 日期数组 - 工作日期
  SetLength(Result.Employees[1].WorkDates, 4);
  Result.Employees[1].WorkDates[0] := EncodeDate(2024, 1, 10);
  Result.Employees[1].WorkDates[1] := EncodeDate(2024, 2, 15);
  Result.Employees[1].WorkDates[2] := EncodeDate(2024, 3, 20);
  Result.Employees[1].WorkDates[3] := EncodeDate(2024, 4, 25);

  // 时间数组 - 工作时间
  SetLength(Result.Employees[1].WorkTimes, 2);
  Result.Employees[1].WorkTimes[0] := EncodeTime(8, 30, 0, 0);
  Result.Employees[1].WorkTimes[1] := EncodeTime(17, 30, 0, 0);

  // 日期时间数组 - 考勤记录
  SetLength(Result.Employees[1].AttendanceRecords, 2);
  Result.Employees[1].AttendanceRecords[0] := EncodeDateTime(2024, 6, 2, 8, 45, 0, 0);
  Result.Employees[1].AttendanceRecords[1] := EncodeDateTime(2024, 6, 2, 17, 45, 0, 0);

  // 枚举数组已移除 - 项目状态

  // 布尔数组 - 任务完成状态
  SetLength(Result.Employees[1].TaskCompletions, 4);
  Result.Employees[1].TaskCompletions[0] := True;
  Result.Employees[1].TaskCompletions[1] := False;
  Result.Employees[1].TaskCompletions[2] := True;
  Result.Employees[1].TaskCompletions[3] := True;

  // 员工3 - 王五 (离职状态)
  Result.Employees[2].EmployeeID := 1003;
  Result.Employees[2].FirstName := '五';
  Result.Employees[2].LastName := '王';
  Result.Employees[2].FullName := '王五';
  Result.Employees[2].DateOfBirth := EncodeDate(1990, 12, 5);
  Result.Employees[2].HireDate := EncodeDateTime(2015, 1, 15, 9, 0, 0, 0);
  Result.Employees[2].Salary := 100000;
  Result.Employees[2].HourlyRate := 50.00;
  Result.Employees[2].Status := esTerminated;
  Result.Employees[2].Department := deptFinance;
  Result.Employees[2].IsManager := False;

  Result.Employees[2].ContactInfo.Email := 'wangwu@former.com';
  Result.Employees[2].ContactInfo.Phone := '+86-10-12345680';
  Result.Employees[2].ContactInfo.Mobile := '+86-13800138006';

  SetLength(Result.Employees[2].Addresses, 1);
  Result.Employees[2].Addresses[0].Street := '丰台区南四环西路4号';
  Result.Employees[2].Addresses[0].City := '北京市';
  Result.Employees[2].Addresses[0].State := '丰台区';
  Result.Employees[2].Addresses[0].ZipCode := '100071';
  Result.Employees[2].Addresses[0].Country := '中国';
  Result.Employees[2].Addresses[0].IsPrimary := True;

  SetLength(Result.Employees[2].Skills, 2);
  Result.Employees[2].Skills[0] := '财务会计';
  Result.Employees[2].Skills[1] := '税务筹划';

  SetLength(Result.Employees[2].EmergencyContacts, 1);
  Result.Employees[2].EmergencyContacts[0].Name := '王兄弟';
  Result.Employees[2].EmergencyContacts[0].Relationship := '兄弟';
  Result.Employees[2].EmergencyContacts[0].Phone := '+86-13800138007';

  // 新增数组类型测试数据 - 员工3（离职员工，数组为空或少量数据）
  // 整数数组 - 绩效评分（空数组）
  SetLength(Result.Employees[2].PerformanceScores, 0);

  // 浮点数组 - 奖金历史（少量数据）
  SetLength(Result.Employees[2].BonusHistory, 1);
  Result.Employees[2].BonusHistory[0] := 5000.00;

  // 日期数组 - 工作日期（空数组）
  SetLength(Result.Employees[2].WorkDates, 0);

  // 时间数组 - 工作时间（少量数据）
  SetLength(Result.Employees[2].WorkTimes, 1);
  Result.Employees[2].WorkTimes[0] := EncodeTime(9, 0, 0, 0);

  // 日期时间数组 - 考勤记录（空数组）
  SetLength(Result.Employees[2].AttendanceRecords, 0);

  // 枚举数组已移除 - 项目状态（少量数据）

  // 布尔数组 - 任务完成状态（少量数据）
  SetLength(Result.Employees[2].TaskCompletions, 2);
  Result.Employees[2].TaskCompletions[0] := False;
  Result.Employees[2].TaskCompletions[1] := False;

  // 董事会成员
  SetLength(Result.BoardMembers, 3);
  Result.BoardMembers[0].Name := '董事长';
  Result.BoardMembers[0].Position := '董事会主席';
  Result.BoardMembers[0].Since := EncodeDate(2010, 3, 15);
  Result.BoardMembers[0].Email := 'chairman@techinnovation.com';

  Result.BoardMembers[1].Name := 'CEO';
  Result.BoardMembers[1].Position := '首席执行官';
  Result.BoardMembers[1].Since := EncodeDate(2010, 3, 15);
  Result.BoardMembers[1].Email := 'ceo@techinnovation.com';

  Result.BoardMembers[2].Name := 'CFO';
  Result.BoardMembers[2].Position := '首席财务官';
  Result.BoardMembers[2].Since := EncodeDate(2010, 3, 15);
  Result.BoardMembers[2].Email := 'cfo@techinnovation.com';

  // 财务数据
  Result.FinancialData.AnnualRevenue := 50000000;
  Result.FinancialData.MarketCap := 200000000;
  Result.FinancialData.StockPrice := 45.67;
  Result.FinancialData.Currency := 'CNY';
  Result.FinancialData.FiscalYearEnd := EncodeDate(2024, 12, 31);

  // 设置
  Result.Settings.TimeZone := 'Asia/Shanghai';
  Result.Settings.Language := 'zh-CN';
  Result.Settings.Currency := 'CNY';
  Result.Settings.DateFormat := 'yyyy-MM-dd';
  Result.Settings.TimeFormat := 'HH:mm:ss';

  SetLength(Result.Settings.Features, 4);
  Result.Settings.Features[0].FeatureName := 'MultiLanguageSupport';
  Result.Settings.Features[0].Enabled := True;
  Result.Settings.Features[0].Config := '{"languages":["zh-CN","en-US"]}';

  Result.Settings.Features[1].FeatureName := 'AdvancedReporting';
  Result.Settings.Features[1].Enabled := True;
  Result.Settings.Features[1].Config := '{"reportTypes":["financial","operational","hr"]}';

  Result.Settings.Features[2].FeatureName := 'MobileAccess';
  Result.Settings.Features[2].Enabled := True;
  Result.Settings.Features[2].Config := '{"platforms":["iOS","Android"]}';

  Result.Settings.Features[3].FeatureName := 'CloudIntegration';
  Result.Settings.Features[3].Enabled := False;
  Result.Settings.Features[3].Config := '{"providers":["AWS","Azure"]}';
end;

{ 测试函数 }

procedure TestSerializationPerformance(const Company: TCompany; var Result: TTestResult);
var
  StartTime: TDateTime;
  JsonStr: string;
begin
  StartTime := Now;
  try
    JsonStr := TJsonRecordConverter.RecordToJson<TCompany>(Company);
    Result.Success := True;
    Result.ExecutionTime := MilliSecondsBetween(Now, StartTime);
    Result.DataSize := Length(JsonStr);
    Result.ErrorMessage := '';

    Writeln('序列化成功:');
    Writeln('  执行时间: ' + FormatFloat('0.000', Result.ExecutionTime) + ' ms');
    Writeln('  数据大小: ' + FormatFloat('#,##0', Result.DataSize) + ' 字符');
    Writeln('  JSON预览: ' + Copy(JsonStr, 1, 200) + '...');
    Writeln;
  except
    on E: Exception do
    begin
      Result.Success := False;
      Result.ErrorMessage := E.Message;
      Result.ExecutionTime := MilliSecondsBetween(Now, StartTime);
      Writeln('序列化失败: ' + E.Message);
    end;
  end;
end;

procedure TestDeserializationPerformance(const JsonStr: string; var Result: TTestResult);
var
  StartTime: TDateTime;
  Company: TCompany;
begin
  StartTime := Now;
  try
    Company := TJsonRecordConverter.JsonToRecord<TCompany>(JsonStr);
    Result.Success := True;
    Result.ExecutionTime := MilliSecondsBetween(Now, StartTime);
    Result.DataSize := Length(JsonStr);
    Result.ErrorMessage := '';

    Writeln('反序列化成功:');
    Writeln('  执行时间: ' + FormatFloat('0.000', Result.ExecutionTime) + ' ms');
    Writeln('  数据大小: ' + FormatFloat('#,##0', Result.DataSize) + ' 字符');
    Writeln('  公司验证: ' + Company.CompanyName);
    Writeln('  员工数量: ' + IntToStr(Length(Company.Employees)));
    Writeln('  部门数量: ' + IntToStr(Length(Company.Departments)));
    Writeln;
  except
    on E: Exception do
    begin
      Result.Success := False;
      Result.ErrorMessage := E.Message;
      Result.ExecutionTime := MilliSecondsBetween(Now, StartTime);
      Writeln('反序列化失败: ' + E.Message);
    end;
  end;
end;

procedure TestRoundTripPerformance(const Company: TCompany; var Result: TTestResult);
var
  StartTime: TDateTime;
  JsonStr: string;
  Company2: TCompany;
  JsonStr2: string;
begin
  StartTime := Now;
  try
    // 序列化
    JsonStr := TJsonRecordConverter.RecordToJson<TCompany>(Company);
    // 反序列化
    Company2 := TJsonRecordConverter.JsonToRecord<TCompany>(JsonStr);
    // 再次序列化
    JsonStr2 := TJsonRecordConverter.RecordToJson<TCompany>(Company2);

    Result.Success := (JsonStr = JsonStr2);
    Result.ExecutionTime := MilliSecondsBetween(Now, StartTime);
    Result.DataSize := Length(JsonStr);

    if Result.Success then
      Result.ErrorMessage := ''
    else
      Result.ErrorMessage := '往返序列化结果不一致';

    Writeln('往返序列化测试:');
    Writeln('  执行时间: ' + FormatFloat('0.000', Result.ExecutionTime) + ' ms');
    Writeln('  数据一致性: ' + BoolToStr(Result.Success));
    Writeln;
  except
    on E: Exception do
    begin
      Result.Success := False;
      Result.ErrorMessage := E.Message;
      Result.ExecutionTime := MilliSecondsBetween(Now, StartTime);
      Writeln('往返序列化失败: ' + E.Message);
    end;
  end;
end;

procedure ValidateArrayTypes(const Company: TCompany);
begin
  Writeln('=== 数组类型验证 ===');
  Writeln;

  if Length(Company.Employees) = 0 then
  begin
    Writeln('错误: 没有员工数据进行数组验证');
    Exit;
  end;

  // 验证员工1的数组数据
  Writeln('员工1 (张三) 数组数据验证:');

  // 整数数组 - 绩效评分
  Writeln('  绩效评分数组:');
  Writeln('    长度: ' + IntToStr(Length(Company.Employees[0].PerformanceScores)));
  if Length(Company.Employees[0].PerformanceScores) > 0 then
  begin
    Write('    值: [');
    for var I := 0 to High(Company.Employees[0].PerformanceScores) do
    begin
      if I > 0 then
        Write(', ');
      Write(Company.Employees[0].PerformanceScores[I]);
    end;
    Writeln(']');
  end;

  // 浮点数组 - 奖金历史
  Writeln('  奖金历史数组:');
  Writeln('    长度: ' + IntToStr(Length(Company.Employees[0].BonusHistory)));
  if Length(Company.Employees[0].BonusHistory) > 0 then
  begin
    Write('    值: [');
    for var I := 0 to High(Company.Employees[0].BonusHistory) do
    begin
      if I > 0 then
        Write(', ');
      Write(FormatFloat('0.00', Company.Employees[0].BonusHistory[I]));
    end;
    Writeln(']');
  end;

  // 日期数组 - 工作日期
  Writeln('  工作日期数组:');
  Writeln('    长度: ' + IntToStr(Length(Company.Employees[0].WorkDates)));
  if Length(Company.Employees[0].WorkDates) > 0 then
  begin
    Write('    值: [');
    for var I := 0 to High(Company.Employees[0].WorkDates) do
    begin
      if I > 0 then
        Write(', ');
      Write(DateToStr(Company.Employees[0].WorkDates[I]));
    end;
    Writeln(']');
  end;

  // 时间数组 - 工作时间
  Writeln('  工作时间数组:');
  Writeln('    长度: ' + IntToStr(Length(Company.Employees[0].WorkTimes)));
  if Length(Company.Employees[0].WorkTimes) > 0 then
  begin
    Write('    值: [');
    for var I := 0 to High(Company.Employees[0].WorkTimes) do
    begin
      if I > 0 then
        Write(', ');
      Write(TimeToStr(Company.Employees[0].WorkTimes[I]));
    end;
    Writeln(']');
  end;

  // 日期时间数组 - 考勤记录
  Writeln('  考勤记录数组:');
  Writeln('    长度: ' + IntToStr(Length(Company.Employees[0].AttendanceRecords)));
  if Length(Company.Employees[0].AttendanceRecords) > 0 then
  begin
    Write('    值: [');
    for var I := 0 to High(Company.Employees[0].AttendanceRecords) do
    begin
      if I > 0 then
        Write(', ');
      Write(DateTimeToStr(Company.Employees[0].AttendanceRecords[I]));
    end;
    Writeln(']');
  end;

  // 枚举数组已移除 - 项目状态

  // 布尔数组 - 任务完成状态
  Writeln('  任务完成状态数组:');
  Writeln('    长度: ' + IntToStr(Length(Company.Employees[0].TaskCompletions)));
  if Length(Company.Employees[0].TaskCompletions) > 0 then
  begin
    Write('    值: [');
    for var I := 0 to High(Company.Employees[0].TaskCompletions) do
    begin
      if I > 0 then
        Write(', ');
      Write(BoolToStr(Company.Employees[0].TaskCompletions[I], True));
    end;
    Writeln(']');
  end;

  Writeln;

  // 验证员工2的数组数据
  Writeln('员工2 (李四) 数组数据验证:');
  Writeln('  绩效评分数组长度: ' + IntToStr(Length(Company.Employees[1].PerformanceScores)));
  Writeln('  奖金历史数组长度: ' + IntToStr(Length(Company.Employees[1].BonusHistory)));
  Writeln('  工作日期数组长度: ' + IntToStr(Length(Company.Employees[1].WorkDates)));
  Writeln('  工作时间数组长度: ' + IntToStr(Length(Company.Employees[1].WorkTimes)));
  Writeln('  考勤记录数组长度: ' + IntToStr(Length(Company.Employees[1].AttendanceRecords)));
  // 项目状态数组已移除
  Writeln('  任务完成状态数组长度: ' + IntToStr(Length(Company.Employees[1].TaskCompletions)));
  Writeln;

  // 验证员工3的数组数据（离职员工，主要为空数组）
  Writeln('员工3 (王五) 数组数据验证:');
  Writeln('  绩效评分数组长度: ' + IntToStr(Length(Company.Employees[2].PerformanceScores)) + ' (空数组)');
  Writeln('  奖金历史数组长度: ' + IntToStr(Length(Company.Employees[2].BonusHistory)));
  Writeln('  工作日期数组长度: ' + IntToStr(Length(Company.Employees[2].WorkDates)) + ' (空数组)');
  Writeln('  工作时间数组长度: ' + IntToStr(Length(Company.Employees[2].WorkTimes)));
  Writeln('  考勤记录数组长度: ' + IntToStr(Length(Company.Employees[2].AttendanceRecords)) + ' (空数组)');
  // 项目状态数组已移除
  Writeln('  任务完成状态数组长度: ' + IntToStr(Length(Company.Employees[2].TaskCompletions)));
  Writeln;
end;

procedure ValidateComplexData(const Company: TCompany);
begin
  Writeln('=== 数据验证 ===');
  Writeln;

  // 公司基本信息验证
  Writeln('公司信息:');
  Writeln('  公司ID: ' + Company.CompanyID);
  Writeln('  公司名称: ' + Company.CompanyName);
  Writeln('  成立日期: ' + DateToStr(Company.FoundedDate));
  Writeln('  税务ID: ' + Company.TaxID);
  Writeln;

  // 联系方式验证
  Writeln('联系方式:');
  Writeln('  邮箱: ' + Company.ContactInfo.Email);
  Writeln('  电话: ' + Company.ContactInfo.Phone);
  Writeln('  传真: ' + Company.ContactInfo.Fax);
  Writeln('  网站: ' + Company.ContactInfo.Website);
  Writeln;

  // 总部地址验证
  Writeln('总部地址:');
  Writeln('  街道: ' + Company.Headquarters.Street);
  Writeln('  城市: ' + Company.Headquarters.City);
  Writeln('  州/省: ' + Company.Headquarters.State);
  Writeln('  邮编: ' + Company.Headquarters.ZipCode);
  Writeln('  国家: ' + Company.Headquarters.Country);
  Writeln('  主要地址: ' + BoolToStr(Company.Headquarters.IsPrimary));
  Writeln;

  // 部门验证
  Writeln('部门信息 (共 ' + IntToStr(Length(Company.Departments)) + ' 个部门):');
  for var I := 0 to High(Company.Departments) do
  begin
    Writeln('  部门 ' + IntToStr(I + 1) + ':');
    Writeln('    部门ID: ' + IntToStr(Ord(Company.Departments[I].DepartmentID)));
    Writeln('    部门名称: ' + Company.Departments[I].DepartmentName);
    Writeln('    经理ID: ' + IntToStr(Company.Departments[I].ManagerID));
    Writeln('    预算: ' + FormatFloat('#,##0.00', Company.Departments[I].Budget));
    Writeln('    员工数: ' + IntToStr(Company.Departments[I].EmployeeCount));
    Writeln('    状态: ' + BoolToStr(Company.Departments[I].Active));
    Writeln('    创建时间: ' + DateTimeToStr(Company.Departments[I].CreatedDate));
  end;
  Writeln;

  // 员工验证
  Writeln('员工信息 (共 ' + IntToStr(Length(Company.Employees)) + ' 名员工):');
  for var I := 0 to High(Company.Employees) do
  begin
    var Emp := Company.Employees[I];
    Writeln('  员工 ' + IntToStr(I + 1) + ':');
    Writeln('    员工ID: ' + IntToStr(Emp.EmployeeID));
    Writeln('    姓名: ' + Emp.FullName);
    Writeln('    出生日期: ' + DateToStr(Emp.DateOfBirth));
    Writeln('    入职日期: ' + DateTimeToStr(Emp.HireDate));
    Writeln('    年薪: ' + FormatFloat('#,##0.00', Emp.Salary));
    Writeln('    时薪: ' + FormatFloat('#,##0.00', Emp.HourlyRate));
    Writeln('    状态: ' + IntToStr(Ord(Emp.Status)));
    Writeln('    部门: ' + IntToStr(Ord(Emp.Department)));
    Writeln('    是否经理: ' + BoolToStr(Emp.IsManager));
    Writeln('    邮箱: ' + Emp.ContactInfo.Email);
    Writeln('    地址数: ' + IntToStr(Length(Emp.Addresses)));
    Writeln('    技能数: ' + IntToStr(Length(Emp.Skills)));
    Writeln('    紧急联系人数: ' + IntToStr(Length(Emp.EmergencyContacts)));
  end;
  Writeln;

  // 董事会成员验证
  Writeln('董事会成员 (共 ' + IntToStr(Length(Company.BoardMembers)) + ' 名):');
  for var I := 0 to High(Company.BoardMembers) do
  begin
    Writeln('  成员 ' + IntToStr(I + 1) + ':');
    Writeln('    姓名: ' + Company.BoardMembers[I].Name);
    Writeln('    职位: ' + Company.BoardMembers[I].Position);
    Writeln('    任职时间: ' + DateToStr(Company.BoardMembers[I].Since));
    Writeln('    邮箱: ' + Company.BoardMembers[I].Email);
  end;
  Writeln;

  // 财务数据验证
  Writeln('财务数据:');
  Writeln('  年收入: ' + FormatFloat('#,##0.00', Company.FinancialData.AnnualRevenue));
  Writeln('  市值: ' + FormatFloat('#,##0.00', Company.FinancialData.MarketCap));
  Writeln('  股价: ' + FormatFloat('#,##0.00', Company.FinancialData.StockPrice));
  Writeln('  货币: ' + Company.FinancialData.Currency);
  Writeln('  财年末: ' + DateToStr(Company.FinancialData.FiscalYearEnd));
  Writeln;

  // 设置验证
  Writeln('系统设置:');
  Writeln('  时区: ' + Company.Settings.TimeZone);
  Writeln('  语言: ' + Company.Settings.Language);
  Writeln('  货币: ' + Company.Settings.Currency);
  Writeln('  日期格式: ' + Company.Settings.DateFormat);
  Writeln('  时间格式: ' + Company.Settings.TimeFormat);
  Writeln('  功能特性数: ' + IntToStr(Length(Company.Settings.Features)));
end;

procedure RunAllTests;
var
  Company: TCompany;
  JsonStr: string;
  SerializeResult, DeserializeResult, RoundTripResult: TTestResult;
begin
  Writeln('=== 完整JSON转换器测试套件 ===');
  Writeln('版本: 1.0.0');
  Writeln('测试时间: ' + DateTimeToStr(Now));
  Writeln('=====================================');
  Writeln;

  try
    // 生成测试数据
    Writeln('1. 生成复杂测试数据...');
    Company := GenerateTestCompany;
    Writeln('   ? 测试数据生成完成');
    Writeln;

    // 验证原始数据
    Writeln('2. 验证原始数据完整性...');
    ValidateComplexData(Company);
    Writeln('   ? 原始数据验证完成');
    Writeln;

    // 数组类型验证
    Writeln('2.1 验证数组类型数据...');
    ValidateArrayTypes(Company);
    Writeln('   ? 数组类型验证完成');
    Writeln;

    // 序列化测试
    Writeln('3. 执行序列化性能测试...');
    TestSerializationPerformance(Company, SerializeResult);

    if SerializeResult.Success then
    begin
      JsonStr := TJsonRecordConverter.RecordToJson<TCompany>(Company);

      // 反序列化测试
      Writeln('4. 执行反序列化性能测试...');
      TestDeserializationPerformance(JsonStr, DeserializeResult);

      if DeserializeResult.Success then
      begin
        // 往返序列化测试
        Writeln('5. 执行往返序列化测试...');
        TestRoundTripPerformance(Company, RoundTripResult);

        // 最终验证
        if RoundTripResult.Success then
        begin
          Writeln('6. 最终数据验证...');
          var Company2 := TJsonRecordConverter.JsonToRecord<TCompany>(JsonStr);
          ValidateComplexData(Company2);
          Writeln('   ? 最终数据验证完成');
          Writeln;

          // 最终数组类型验证
          Writeln('6.1 验证反序列化后的数组类型数据...');
          ValidateArrayTypes(Company2);
          Writeln('   ? 反序列化数组类型验证完成');
        end;
      end;
    end;

    // 测试总结
    Writeln;
    Writeln('=== 测试总结 ===');
    Writeln('序列化测试: ' + BoolToStr(SerializeResult.Success));
    if not SerializeResult.Success then
      Writeln('  错误: ' + SerializeResult.ErrorMessage);

    Writeln('反序列化测试: ' + BoolToStr(DeserializeResult.Success));
    if not DeserializeResult.Success then
      Writeln('  错误: ' + DeserializeResult.ErrorMessage);

    Writeln('往返序列化测试: ' + BoolToStr(RoundTripResult.Success));
    if not RoundTripResult.Success then
      Writeln('  错误: ' + RoundTripResult.ErrorMessage);

    Writeln;
    Writeln('性能统计:');
    Writeln('  序列化时间: ' + FormatFloat('0.000', SerializeResult.ExecutionTime) + ' ms');
    Writeln('  反序列化时间: ' + FormatFloat('0.000', DeserializeResult.ExecutionTime) + ' ms');
    Writeln('  往返总时间: ' + FormatFloat('0.000', RoundTripResult.ExecutionTime) + ' ms');
    Writeln('  数据大小: ' + FormatFloat('#,##0', SerializeResult.DataSize) + ' 字符');

    var AllPassed := SerializeResult.Success and DeserializeResult.Success and RoundTripResult.Success;
    Writeln;
    Writeln('总体结果: ' + BoolToStr(AllPassed));
    Readln;
  except
    on E: Exception do
    begin
      Writeln('测试执行失败: ' + E.Message);
    end;
  end;
end;

begin
  try
    RunAllTests;
  except
    on E: Exception do
      Writeln('程序异常: ' + E.Message);
  end;

  Writeln;
  Writeln('按回车键退出...');
//  Readln;
end.

