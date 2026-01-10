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
  TPriority = (prLow, prMedium, prHigh, prCritical);

  // 董事会成员信息
  TBoardMember = record
    Name: string;
    Position: string;
    Since: TDate;
    Email: string;
  end;

  // 紧急联系人信息
  TEmergencyContact = record
    Name: string;
    Relationship: string;
    Phone: string;
  end;

  // 财务数据
  TFinancialData = record
    AnnualRevenue: Currency;
    MarketCap: Currency;
    StockPrice: Double;
    Currency: string;
    FiscalYearEnd: TDate;
  end;

  // 功能特性
  TFeature = record
    FeatureName: string;
    Enabled: Boolean;
    Config: string;
  end;

  // 设置信息
  TSettings = record
    TimeZone: string;
    Language: string;
    Currency: string;
    DateFormat: string;
    TimeFormat: string;
    Features: array of TFeature;
  end;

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

  // 打包记录 - 短字符串测试
  TShortStringRecord = packed record
    PCBName: string[31];          // 短字符串
    Description: string[50];      // 较长的短字符串
    Code: string[10];             // 短短字符串
    Active: Boolean;              // 布尔值
    Version: Integer;             // 整数
  end;

  // 打包记录 - 定长数组测试
  TFixedArrayRecord = packed record
    ID: Integer;
    Data: array[0..4] of Integer;           // 整数数组
    Matrix: array[0..2, 0..2] of Double;     // 二维双精度数组
    Flags: array[0..7] of Boolean;          // 布尔数组
    Values: array[0..9] of Integer;         // 较大的整数数组
    Name: string[20];                         // 短字符串
  end;

  // 打包记录 - 边界情况测试
  TEdgeCasePackedRecord = packed record
    SmallArray: array[0..1] of Integer;      // 小数组
    LargeArray: array[0..9] of Double;        // 大数组
    BoolArray: array[0..15] of Boolean;       // 大布尔数组
    LongString: string[50];                  // 长字符串
    Status: TEmployeeStatus;                    // 枚举
    Priority: TPriority;                      // 另一个枚举
  end;

  // 复杂打包记录 - 综合测试
  TComplexPackedRecord = packed record
    Header: string[15];                        // 头部短字符串
    Count: Integer;                              // 计数
    Matrix: array[0..2, 0..2] of Double;       // 3x3矩阵
    Flags: array[0..7] of Boolean;             // 8个布尔标志
    Data: array[0..4] of Integer;               // 5个整数数据
    Ratio: Double;                               // 比例
    IsActive: Boolean;                          // 激活状态
    Category: string[25];                       // 分类短字符串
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
    EmergencyContacts: array of TEmergencyContact;
    // 各种数组类型测试
    PerformanceScores: array of Integer;        // 整数数组
    BonusHistory: array of Double;              // 浮点数组
    WorkDates: array of TDate;                  // 日期数组
    WorkTimes: array of TTime;                  // 时间数组
    AttendanceRecords: array of TDateTime;      // 日期时间数组
    TaskCompletions: array of Boolean;          // 布尔数组
    PriorityLevels: array of TPriority;         // 枚举数组
    // 打包记录测试
    ShortStringData: TShortStringRecord;        // 短字符串打包记录
    FixedArrayData: TFixedArrayRecord;           // 定长数组打包记录
    EdgeCaseData: TEdgeCasePackedRecord;        // 边界情况打包记录
    ComplexData: TComplexPackedRecord;          // 复杂打包记录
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
    // 打包记录测试
    ShortStringInfo: TShortStringRecord;
    FixedArrayMetrics: TFixedArrayRecord;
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
    BoardMembers: array of TBoardMember;
    FinancialData: TFinancialData;
    Settings: TSettings;
    // 打包记录测试
    CompanyShortStrings: TShortStringRecord;
    CompanyFixedArrays: TFixedArrayRecord;
    CompanyEdgeCases: TEdgeCasePackedRecord;
    CompanyComplexData: TComplexPackedRecord;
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

function GenerateTestShortStringRecord: TShortStringRecord;
begin
  Result.PCBName := 'PCB_MAIN_CONTROLLER_V2.1';
  Result.Description := 'This is a test PCB for main controller board';
  Result.Code := 'CTRL001';
  Result.Active := True;
  Result.Version := 21;
end;

function GenerateTestFixedArrayRecord: TFixedArrayRecord;
var
  I, J: Integer;
begin
  Result.ID := 9999;
  
  // 初始化整数数组
  for I := 0 to 4 do
    Result.Data[I] := I * 10;
  
  // 初始化二维矩阵
  for I := 0 to 2 do
    for J := 0 to 2 do
      Result.Matrix[I, J] := I * 3.0 + J;
  
  // 初始化布尔数组
  for I := 0 to 7 do
    Result.Flags[I] := (I mod 2 = 0);
  
  // 初始化大整数数组
  for I := 0 to 9 do
    Result.Values[I] := I * 100;
  
  Result.Name := 'TestArrayRecord';
end;

function GenerateTestEdgeCaseRecord: TEdgeCasePackedRecord;
var
  I: Integer;
begin
  // 小数组
  for I := 0 to 1 do
    Result.SmallArray[I] := I + 1;
  
  // 大数组
  for I := 0 to 9 do
    Result.LargeArray[I] := I * 1.5;
  
  // 大布尔数组
  for I := 0 to 15 do
    Result.BoolArray[I] := (I mod 3 = 0);
  
  // 长字符串
  Result.LongString := 'This is a very long string for testing edge cases';
  
  Result.Status := esActive;
  Result.Priority := prHigh;
end;

function GenerateTestComplexPackedRecord: TComplexPackedRecord;
var
  I, J: Integer;
begin
  Result.Header := 'COMPLEX_DATA';
  Result.Count := 42;
  
  // 初始化3x3矩阵
  for I := 0 to 2 do
    for J := 0 to 2 do
      Result.Matrix[I, J] := (I + 1) * (J + 1) * 0.5;
  
  // 初始化布尔标志
  for I := 0 to 7 do
    Result.Flags[I] := (I < 5);
  
  // 初始化数据数组
  for I := 0 to 4 do
    Result.Data[I] := I * 2;
  
  Result.Ratio := 3.14159;
  Result.IsActive := True;
  Result.Category := 'ComplexTestCategory';
end;

function GenerateTestCompany: TCompany;
begin
  // 公司基本信息
  Result.CompanyID := 'COMP-2024-001';
  Result.CompanyName := '科技创新有限公司';
  Result.LegalName := '科技创新有限公司 (Tech Innovation Co., Ltd.)';
  Result.TaxID := '91110000123456789X';
  Result.FoundedDate := EncodeDate(2010, 3, 15);

  // 打包记录测试数据
  Result.CompanyShortStrings := GenerateTestShortStringRecord;
  Result.CompanyFixedArrays := GenerateTestFixedArrayRecord;
  Result.CompanyEdgeCases := GenerateTestEdgeCaseRecord;
  Result.CompanyComplexData := GenerateTestComplexPackedRecord;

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
  Result.Departments[0].ShortStringInfo := GenerateTestShortStringRecord;
  Result.Departments[0].FixedArrayMetrics := GenerateTestFixedArrayRecord;

  // 人力资源部
  Result.Departments[1].DepartmentID := deptHR;
  Result.Departments[1].DepartmentName := '人力资源部';
  Result.Departments[1].ManagerID := 1002;
  Result.Departments[1].Budget := 2000000;
  Result.Departments[1].EmployeeCount := 8;
  Result.Departments[1].Active := True;
  Result.Departments[1].CreatedDate := EncodeDateTime(2010, 4, 1, 9, 0, 0, 0);
  Result.Departments[1].ShortStringInfo := GenerateTestShortStringRecord;
  Result.Departments[1].FixedArrayMetrics := GenerateTestFixedArrayRecord;

  // 财务部
  Result.Departments[2].DepartmentID := deptFinance;
  Result.Departments[2].DepartmentName := '财务部';
  Result.Departments[2].ManagerID := 1003;
  Result.Departments[2].Budget := 1500000;
  Result.Departments[2].EmployeeCount := 6;
  Result.Departments[2].Active := True;
  Result.Departments[2].CreatedDate := EncodeDateTime(2010, 3, 20, 9, 0, 0, 0);
  Result.Departments[2].ShortStringInfo := GenerateTestShortStringRecord;
  Result.Departments[2].FixedArrayMetrics := GenerateTestFixedArrayRecord;

  // 销售部
  Result.Departments[3].DepartmentID := deptSales;
  Result.Departments[3].DepartmentName := '销售部';
  Result.Departments[3].ManagerID := 1004;
  Result.Departments[3].Budget := 3000000;
  Result.Departments[3].EmployeeCount := 15;
  Result.Departments[3].Active := True;
  Result.Departments[3].CreatedDate := EncodeDateTime(2010, 4, 15, 9, 0, 0, 0);
  Result.Departments[3].ShortStringInfo := GenerateTestShortStringRecord;
  Result.Departments[3].FixedArrayMetrics := GenerateTestFixedArrayRecord;

  // 市场部
  Result.Departments[4].DepartmentID := deptMarketing;
  Result.Departments[4].DepartmentName := '市场部';
  Result.Departments[4].ManagerID := 1005;
  Result.Departments[4].Budget := 2500000;
  Result.Departments[4].EmployeeCount := 12;
  Result.Departments[4].Active := True;
  Result.Departments[4].CreatedDate := EncodeDateTime(2010, 5, 1, 9, 0, 0, 0);
  Result.Departments[4].ShortStringInfo := GenerateTestShortStringRecord;
  Result.Departments[4].FixedArrayMetrics := GenerateTestFixedArrayRecord;

  // 员工信息
  SetLength(Result.Employees, 3);

  // 员工1 - 经理
  Result.Employees[0].EmployeeID := 1001;
  Result.Employees[0].FirstName := '张';
  Result.Employees[0].LastName := '三';
  Result.Employees[0].FullName := '张三';
  Result.Employees[0].DateOfBirth := EncodeDate(1985, 6, 15);
  Result.Employees[0].HireDate := EncodeDateTime(2010, 3, 15, 9, 30, 0, 0);
  Result.Employees[0].Salary := 150000;
  Result.Employees[0].HourlyRate := 75.50;
  Result.Employees[0].Status := esActive;
  Result.Employees[0].Department := deptIT;
  Result.Employees[0].IsManager := True;

  // 打包记录测试数据
  Result.Employees[0].ShortStringData := GenerateTestShortStringRecord;
  Result.Employees[0].FixedArrayData := GenerateTestFixedArrayRecord;
  Result.Employees[0].EdgeCaseData := GenerateTestEdgeCaseRecord;
  Result.Employees[0].ComplexData := GenerateTestComplexPackedRecord;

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

  // 各种数组类型测试 - 员工1
  // 整数数组 - 绩效分数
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

  // 布尔数组 - 任务完成状态
  SetLength(Result.Employees[0].TaskCompletions, 6);
  Result.Employees[0].TaskCompletions[0] := True;
  Result.Employees[0].TaskCompletions[1] := True;
  Result.Employees[0].TaskCompletions[2] := False;
  Result.Employees[0].TaskCompletions[3] := True;
  Result.Employees[0].TaskCompletions[4] := False;
  Result.Employees[0].TaskCompletions[5] := True;

  // 枚举数组 - 优先级级别
  SetLength(Result.Employees[0].PriorityLevels, 4);
  Result.Employees[0].PriorityLevels[0] := prHigh;
  Result.Employees[0].PriorityLevels[1] := prMedium;
  Result.Employees[0].PriorityLevels[2] := prLow;
  Result.Employees[0].PriorityLevels[3] := prCritical;

  // 员工2 - 普通员工
  Result.Employees[1].EmployeeID := 1002;
  Result.Employees[1].FirstName := '李';
  Result.Employees[1].LastName := '四';
  Result.Employees[1].FullName := '李四';
  Result.Employees[1].DateOfBirth := EncodeDate(1988, 9, 20);
  Result.Employees[1].HireDate := EncodeDateTime(2012, 7, 1, 10, 0, 0, 0);
  Result.Employees[1].Salary := 120000;
  Result.Employees[1].HourlyRate := 60.00;
  Result.Employees[1].Status := esActive;
  Result.Employees[1].Department := deptHR;
  Result.Employees[1].IsManager := False;

  // 打包记录测试数据
  Result.Employees[1].ShortStringData := GenerateTestShortStringRecord;
  Result.Employees[1].FixedArrayData := GenerateTestFixedArrayRecord;
  Result.Employees[1].EdgeCaseData := GenerateTestEdgeCaseRecord;
  Result.Employees[1].ComplexData := GenerateTestComplexPackedRecord;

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
  Result.Employees[1].EmergencyContacts[0].Name := '李妻子';
  Result.Employees[1].EmergencyContacts[0].Relationship := '妻子';
  Result.Employees[1].EmergencyContacts[0].Phone := '+86-13800138005';

  // 各种数组类型测试 - 员工2
  SetLength(Result.Employees[1].PerformanceScores, 3);
  Result.Employees[1].PerformanceScores[0] := 85;
  Result.Employees[1].PerformanceScores[1] := 78;
  Result.Employees[1].PerformanceScores[2] := 82;

  SetLength(Result.Employees[1].BonusHistory, 2);
  Result.Employees[1].BonusHistory[0] := 8000.25;
  Result.Employees[1].BonusHistory[1] := 9500.50;

  SetLength(Result.Employees[1].WorkDates, 4);
  Result.Employees[1].WorkDates[0] := EncodeDate(2024, 1, 10);
  Result.Employees[1].WorkDates[1] := EncodeDate(2024, 2, 15);
  Result.Employees[1].WorkDates[2] := EncodeDate(2024, 3, 20);
  Result.Employees[1].WorkDates[3] := EncodeDate(2024, 4, 25);

  SetLength(Result.Employees[1].WorkTimes, 2);
  Result.Employees[1].WorkTimes[0] := EncodeTime(8, 30, 0, 0);
  Result.Employees[1].WorkTimes[1] := EncodeTime(17, 30, 0, 0);

  SetLength(Result.Employees[1].AttendanceRecords, 2);
  Result.Employees[1].AttendanceRecords[0] := EncodeDateTime(2024, 6, 2, 8, 45, 0, 0);
  Result.Employees[1].AttendanceRecords[1] := EncodeDateTime(2024, 6, 2, 17, 45, 0, 0);

  SetLength(Result.Employees[1].TaskCompletions, 4);
  Result.Employees[1].TaskCompletions[0] := True;
  Result.Employees[1].TaskCompletions[1] := False;
  Result.Employees[1].TaskCompletions[2] := True;
  Result.Employees[1].TaskCompletions[3] := True;

  SetLength(Result.Employees[1].PriorityLevels, 3);
  Result.Employees[1].PriorityLevels[0] := prMedium;
  Result.Employees[1].PriorityLevels[1] := prLow;
  Result.Employees[1].PriorityLevels[2] := prHigh;

  // 员工3 - 离职员工
  Result.Employees[2].EmployeeID := 1003;
  Result.Employees[2].FirstName := '王';
  Result.Employees[2].LastName := '五';
  Result.Employees[2].FullName := '王五';
  Result.Employees[2].DateOfBirth := EncodeDate(1990, 12, 5);
  Result.Employees[2].HireDate := EncodeDateTime(2015, 1, 15, 9, 0, 0, 0);
  Result.Employees[2].Salary := 100000;
  Result.Employees[2].HourlyRate := 50.00;
  Result.Employees[2].Status := esTerminated;
  Result.Employees[2].Department := deptFinance;
  Result.Employees[2].IsManager := False;

  // 打包记录测试数据
  Result.Employees[2].ShortStringData := GenerateTestShortStringRecord;
  Result.Employees[2].FixedArrayData := GenerateTestFixedArrayRecord;
  Result.Employees[2].EdgeCaseData := GenerateTestEdgeCaseRecord;
  Result.Employees[2].ComplexData := GenerateTestComplexPackedRecord;

  Result.Employees[2].ContactInfo.Email := 'wangwu@former.com';
  Result.Employees[2].ContactInfo.Phone := '+86-10-12345680';
  Result.Employees[2].ContactInfo.Mobile := '+86-13800138006';

  SetLength(Result.Employees[2].Addresses, 1);
  Result.Employees[2].Addresses[0].Street := '丰台区科技园文化路4号';
  Result.Employees[2].Addresses[0].City := '北京市';
  Result.Employees[2].Addresses[0].State := '丰台区';
  Result.Employees[2].Addresses[0].ZipCode := '100071';
  Result.Employees[2].Addresses[0].Country := '中国';
  Result.Employees[2].Addresses[0].IsPrimary := True;

  SetLength(Result.Employees[2].Skills, 2);
  Result.Employees[2].Skills[0] := '会计';
  Result.Employees[2].Skills[1] := '税务筹划';

  SetLength(Result.Employees[2].EmergencyContacts, 1);
  Result.Employees[2].EmergencyContacts[0].Name := '王兄弟';
  Result.Employees[2].EmergencyContacts[0].Relationship := '兄弟';
  Result.Employees[2].EmergencyContacts[0].Phone := '+86-13800138007';

  // 各种数组类型测试 - 员工3（离职员工，部分数据为空）
  SetLength(Result.Employees[2].PerformanceScores, 0); // 空数组
  SetLength(Result.Employees[2].BonusHistory, 1);
  Result.Employees[2].BonusHistory[0] := 5000.00;
  SetLength(Result.Employees[2].WorkDates, 0); // 空数组
  SetLength(Result.Employees[2].WorkTimes, 1);
  Result.Employees[2].WorkTimes[0] := EncodeTime(9, 0, 0, 0);
  SetLength(Result.Employees[2].AttendanceRecords, 0); // 空数组
  SetLength(Result.Employees[2].TaskCompletions, 2);
  Result.Employees[2].TaskCompletions[0] := False;
  Result.Employees[2].TaskCompletions[1] := False;
  SetLength(Result.Employees[2].PriorityLevels, 1);
  Result.Employees[2].PriorityLevels[0] := prLow;

  // 董事会成员
  SetLength(Result.BoardMembers, 3);
  Result.BoardMembers[0].Name := '张董事长';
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
    Result.DataSize := 0;
    Result.ErrorMessage := '';

    Writeln('反序列化成功:');
    Writeln('  执行时间: ' + FormatFloat('0.000', Result.ExecutionTime) + ' ms');
    Writeln('  公司名称: ' + Company.CompanyName);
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

procedure TestDataIntegrity(const Original, Restored: TCompany; var Result: TTestResult);
var
  I, J: Integer;
  AllMatch: Boolean;
begin
  AllMatch := True;
  
  try
    // 测试基本字段
    if Original.CompanyID <> Restored.CompanyID then AllMatch := False;
    if Original.CompanyName <> Restored.CompanyName then AllMatch := False;
    if Original.LegalName <> Restored.LegalName then AllMatch := False;
    if Original.TaxID <> Restored.TaxID then AllMatch := False;
    if Original.FoundedDate <> Restored.FoundedDate then AllMatch := False;

    // 测试打包记录数据完整性
    if Original.CompanyShortStrings.PCBName <> Restored.CompanyShortStrings.PCBName then AllMatch := False;
    if Original.CompanyShortStrings.Description <> Restored.CompanyShortStrings.Description then AllMatch := False;
    if Original.CompanyShortStrings.Code <> Restored.CompanyShortStrings.Code then AllMatch := False;
    if Original.CompanyShortStrings.Active <> Restored.CompanyShortStrings.Active then AllMatch := False;
    if Original.CompanyShortStrings.Version <> Restored.CompanyShortStrings.Version then AllMatch := False;

    // 测试定长数组数据
    for I := 0 to 4 do
      if Original.CompanyFixedArrays.Data[I] <> Restored.CompanyFixedArrays.Data[I] then AllMatch := False;
    
    for I := 0 to 2 do
      for J := 0 to 2 do
        if Abs(Original.CompanyFixedArrays.Matrix[I,J] - Restored.CompanyFixedArrays.Matrix[I,J]) > 0.001 then AllMatch := False;
    
    for I := 0 to 7 do
      if Original.CompanyFixedArrays.Flags[I] <> Restored.CompanyFixedArrays.Flags[I] then AllMatch := False;
    
    for I := 0 to 9 do
      if Original.CompanyFixedArrays.Values[I] <> Restored.CompanyFixedArrays.Values[I] then AllMatch := False;
    
    if Original.CompanyFixedArrays.Name <> Restored.CompanyFixedArrays.Name then AllMatch := False;

    // 测试董事会成员数据
    if Length(Original.BoardMembers) <> Length(Restored.BoardMembers) then AllMatch := False;
    
    for I := 0 to High(Original.BoardMembers) do
    begin
      if Original.BoardMembers[I].Name <> Restored.BoardMembers[I].Name then AllMatch := False;
      if Original.BoardMembers[I].Position <> Restored.BoardMembers[I].Position then AllMatch := False;
      if Original.BoardMembers[I].Since <> Restored.BoardMembers[I].Since then AllMatch := False;
      if Original.BoardMembers[I].Email <> Restored.BoardMembers[I].Email then AllMatch := False;
    end;

    // 测试财务数据
    if Original.FinancialData.AnnualRevenue <> Restored.FinancialData.AnnualRevenue then AllMatch := False;
    if Original.FinancialData.MarketCap <> Restored.FinancialData.MarketCap then AllMatch := False;
    if Abs(Original.FinancialData.StockPrice - Restored.FinancialData.StockPrice) > 0.001 then AllMatch := False;
    if Original.FinancialData.Currency <> Restored.FinancialData.Currency then AllMatch := False;
    if Original.FinancialData.FiscalYearEnd <> Restored.FinancialData.FiscalYearEnd then AllMatch := False;

    // 测试设置数据
    if Original.Settings.TimeZone <> Restored.Settings.TimeZone then AllMatch := False;
    if Original.Settings.Language <> Restored.Settings.Language then AllMatch := False;
    if Original.Settings.Currency <> Restored.Settings.Currency then AllMatch := False;
    if Original.Settings.DateFormat <> Restored.Settings.DateFormat then AllMatch := False;
    if Original.Settings.TimeFormat <> Restored.Settings.TimeFormat then AllMatch := False;
    
    // 测试功能特性
    if Length(Original.Settings.Features) <> Length(Restored.Settings.Features) then AllMatch := False;
    
    for I := 0 to High(Original.Settings.Features) do
    begin
      if Original.Settings.Features[I].FeatureName <> Restored.Settings.Features[I].FeatureName then AllMatch := False;
      if Original.Settings.Features[I].Enabled <> Restored.Settings.Features[I].Enabled then AllMatch := False;
      if Original.Settings.Features[I].Config <> Restored.Settings.Features[I].Config then AllMatch := False;
    end;

    // 测试员工数据
    if Length(Original.Employees) <> Length(Restored.Employees) then AllMatch := False;
    
    for I := 0 to High(Original.Employees) do
    begin
      if Original.Employees[I].EmployeeID <> Restored.Employees[I].EmployeeID then AllMatch := False;
      if Original.Employees[I].FirstName <> Restored.Employees[I].FirstName then AllMatch := False;
      if Original.Employees[I].Status <> Restored.Employees[I].Status then AllMatch := False;
      
      // 测试员工打包记录数据
      if Original.Employees[I].ShortStringData.PCBName <> Restored.Employees[I].ShortStringData.PCBName then AllMatch := False;
      if Original.Employees[I].FixedArrayData.ID <> Restored.Employees[I].FixedArrayData.ID then AllMatch := False;
      if Original.Employees[I].EdgeCaseData.Status <> Restored.Employees[I].EdgeCaseData.Status then AllMatch := False;
      if Original.Employees[I].ComplexData.Header <> Restored.Employees[I].ComplexData.Header then AllMatch := False;
      
      // 测试数组数据
      if Length(Original.Employees[I].PerformanceScores) <> Length(Restored.Employees[I].PerformanceScores) then AllMatch := False;
      if Length(Original.Employees[I].Skills) <> Length(Restored.Employees[I].Skills) then AllMatch := False;
      if Length(Original.Employees[I].PriorityLevels) <> Length(Restored.Employees[I].PriorityLevels) then AllMatch := False;
      
      // 测试紧急联系人
      if Length(Original.Employees[I].EmergencyContacts) <> Length(Restored.Employees[I].EmergencyContacts) then AllMatch := False;
      
      for J := 0 to High(Original.Employees[I].EmergencyContacts) do
      begin
        if Original.Employees[I].EmergencyContacts[J].Name <> Restored.Employees[I].EmergencyContacts[J].Name then AllMatch := False;
        if Original.Employees[I].EmergencyContacts[J].Relationship <> Restored.Employees[I].EmergencyContacts[J].Relationship then AllMatch := False;
        if Original.Employees[I].EmergencyContacts[J].Phone <> Restored.Employees[I].EmergencyContacts[J].Phone then AllMatch := False;
      end;
    end;

    Result.Success := AllMatch;
    Result.ErrorMessage := '';
    if AllMatch then
      Result.TestName := '数据完整性测试通过'
    else
      Result.TestName := '数据完整性测试失败';
      
  except
    on E: Exception do
    begin
      Result.Success := False;
      Result.ErrorMessage := E.Message;
      Result.TestName := '数据完整性测试异常: ' + E.Message;
    end;
  end;
end;

procedure TestSpecificPackedRecordFeatures;
var
  Options: TConvertOptions;
  OriginalShort, RestoredShort: TShortStringRecord;
  OriginalFixed, RestoredFixed: TFixedArrayRecord;
  OriginalEdge, RestoredEdge: TEdgeCasePackedRecord;
  OriginalComplex, RestoredComplex: TComplexPackedRecord;
  JsonStr: string;
  AllTestsPassed: Boolean;
begin
  Writeln('=== 特定打包记录功能测试 ===');
  Writeln;
  
  AllTestsPassed := True;
  Options.Init;
  
  try
    // 测试1: 短字符串打包记录
    Writeln('测试1: 短字符串打包记录');
    OriginalShort := GenerateTestShortStringRecord;
    JsonStr := TJsonRecordConverter.RecordToJson<TShortStringRecord>(OriginalShort, Options);
    RestoredShort := TJsonRecordConverter.JsonToRecord<TShortStringRecord>(JsonStr, Options);
    
    if (OriginalShort.PCBName = RestoredShort.PCBName) and
       (OriginalShort.Description = RestoredShort.Description) and
       (OriginalShort.Code = RestoredShort.Code) and
       (OriginalShort.Active = RestoredShort.Active) and
       (OriginalShort.Version = RestoredShort.Version) then
    begin
      Writeln('  ? 短字符串测试通过');
    end
    else
    begin
      Writeln('  ? 短字符串测试失败');
      AllTestsPassed := False;
    end;
    Writeln;
    
    // 测试2: 定长数组打包记录
    Writeln('测试2: 定长数组打包记录');
    OriginalFixed := GenerateTestFixedArrayRecord;
    JsonStr := TJsonRecordConverter.RecordToJson<TFixedArrayRecord>(OriginalFixed, Options);
    RestoredFixed := TJsonRecordConverter.JsonToRecord<TFixedArrayRecord>(JsonStr, Options);
    
    if (OriginalFixed.ID = RestoredFixed.ID) and
       (OriginalFixed.Data[0] = RestoredFixed.Data[0]) and
       (OriginalFixed.Data[4] = RestoredFixed.Data[4]) and
       (Abs(OriginalFixed.Matrix[1,1] - RestoredFixed.Matrix[1,1]) < 0.001) and
       (OriginalFixed.Flags[0] = RestoredFixed.Flags[0]) and
       (OriginalFixed.Flags[7] = RestoredFixed.Flags[7]) and
       (OriginalFixed.Values[9] = RestoredFixed.Values[9]) and
       (OriginalFixed.Name = RestoredFixed.Name) then
    begin
      Writeln('  ? 定长数组测试通过');
    end
    else
    begin
      Writeln('  ? 定长数组测试失败');
      AllTestsPassed := False;
    end;
    Writeln;
    
    // 测试3: 边界情况打包记录
    Writeln('测试3: 边界情况打包记录');
    OriginalEdge := GenerateTestEdgeCaseRecord;
    JsonStr := TJsonRecordConverter.RecordToJson<TEdgeCasePackedRecord>(OriginalEdge, Options);
    RestoredEdge := TJsonRecordConverter.JsonToRecord<TEdgeCasePackedRecord>(JsonStr, Options);
    
    if (OriginalEdge.SmallArray[0] = RestoredEdge.SmallArray[0]) and
       (OriginalEdge.LargeArray[9] = RestoredEdge.LargeArray[9]) and
       (OriginalEdge.BoolArray[15] = RestoredEdge.BoolArray[15]) and
       (OriginalEdge.LongString = RestoredEdge.LongString) and
       (OriginalEdge.Status = RestoredEdge.Status) and
       (OriginalEdge.Priority = RestoredEdge.Priority) then
    begin
      Writeln('  ? 边界情况测试通过');
    end
    else
    begin
      Writeln('  ? 边界情况测试失败');
      AllTestsPassed := False;
    end;
    Writeln;
    
    // 测试4: 复杂打包记录
    Writeln('测试4: 复杂打包记录');
    OriginalComplex := GenerateTestComplexPackedRecord;
    JsonStr := TJsonRecordConverter.RecordToJson<TComplexPackedRecord>(OriginalComplex, Options);
    RestoredComplex := TJsonRecordConverter.JsonToRecord<TComplexPackedRecord>(JsonStr, Options);
    
    if (OriginalComplex.Header = RestoredComplex.Header) and
       (OriginalComplex.Count = RestoredComplex.Count) and
       (Abs(OriginalComplex.Matrix[2,2] - RestoredComplex.Matrix[2,2]) < 0.001) and
       (OriginalComplex.Flags[0] = RestoredComplex.Flags[0]) and
       (OriginalComplex.Data[4] = RestoredComplex.Data[4]) and
       (Abs(OriginalComplex.Ratio - RestoredComplex.Ratio) < 0.001) and
       (OriginalComplex.IsActive = RestoredComplex.IsActive) and
       (OriginalComplex.Category = RestoredComplex.Category) then
    begin
      Writeln('  ? 复杂打包记录测试通过');
    end
    else
    begin
      Writeln('  ? 复杂打包记录测试失败');
      AllTestsPassed := False;
    end;
    Writeln;
    
    if AllTestsPassed then
      Writeln('所有特定打包记录功能测试通过！')
    else
      Writeln('部分打包记录功能测试失败！');
      
  except
    on E: Exception do
    begin
      Writeln('特定打包记录功能测试异常: ' + E.Message);
      AllTestsPassed := False;
    end;
  end;
end;

{ 主程序 }

var
  Company, RestoredCompany: TCompany;
  JsonStr: string;
  SerializeResult, DeserializeResult, IntegrityResult: TTestResult;
  Options: TConvertOptions;
  AllTestsPassed: Boolean;

begin
  try
    Writeln('Delphi JSON转换器 - 完整功能测试');
    Writeln('=====================================');
    Writeln;
    
    // 初始化选项
    Options.Init;
    Options.StrictMode := True; // 启用严格模式测试
    
    // 生成测试数据
    Writeln('生成测试数据...');
    Company := GenerateTestCompany;
    Writeln('测试数据生成完成');
    Writeln;
    
    // 测试特定打包记录功能
    TestSpecificPackedRecordFeatures;
    Writeln;
    
    // 序列化性能测试
    Writeln('=== 序列化性能测试 ===');
    TestSerializationPerformance(Company, SerializeResult);
    if not SerializeResult.Success then
    begin
      Writeln('序列化测试失败，程序终止');
      Exit;
    end;
    JsonStr := TJsonRecordConverter.RecordToJson<TCompany>(Company, Options);
    Writeln;
    
    // 反序列化性能测试
    Writeln('=== 反序列化性能测试 ===');
    TestDeserializationPerformance(JsonStr, DeserializeResult);
    if not DeserializeResult.Success then
    begin
      Writeln('反序列化测试失败，程序终止');
      Exit;
    end;
    RestoredCompany := TJsonRecordConverter.JsonToRecord<TCompany>(JsonStr, Options);
    Writeln;
    
    // 数据完整性测试
    Writeln('=== 数据完整性测试 ===');
    TestDataIntegrity(Company, RestoredCompany, IntegrityResult);
    Writeln(IntegrityResult.TestName);
    if not IntegrityResult.Success then
    begin
      Writeln('数据完整性测试失败: ' + IntegrityResult.ErrorMessage);
    end;
    Writeln;
    
    // 测试严格模式下的错误处理
    Writeln('=== 严格模式错误处理测试 ===');
    try
      // 创建包含未知字段的JSON
      var ModifiedJsonStr := StringReplace(JsonStr, '"CompanyID":', '"UnknownField":"test", "CompanyID":', []);
      var TestCompany := TJsonRecordConverter.JsonToRecord<TCompany>(ModifiedJsonStr, Options);
      Writeln('  ? 严格模式未正确检测未知字段');
    except
      on E: Exception do
      begin
        Writeln('  ? 严格模式正确检测未知字段: ' + E.Message);
      end;
    end;
    Writeln;
    
    // 测试非严格模式
    Writeln('=== 非严格模式测试 ===');
    Options.StrictMode := False;
    try
      var ModifiedJsonStr := StringReplace(JsonStr, '"CompanyID":', '"UnknownField":"test", "CompanyID":', []);
      var TestCompany := TJsonRecordConverter.JsonToRecord<TCompany>(ModifiedJsonStr, Options);
      Writeln('  ? 非严格模式忽略未知字段');
    except
      on E: Exception do
      begin
        Writeln('  ? 非严格模式错误: ' + E.Message);
      end;
    end;
    Writeln;
    
    // 汇总测试结果
    AllTestsPassed := SerializeResult.Success and DeserializeResult.Success and IntegrityResult.Success;
    
    Writeln('=== 测试总结 ===');
    if AllTestsPassed then
    begin
      Writeln('? 所有测试通过！');
      Writeln('  序列化时间: ' + FormatFloat('0.000', SerializeResult.ExecutionTime) + ' ms');
      Writeln('  反序列化时间: ' + FormatFloat('0.000', DeserializeResult.ExecutionTime) + ' ms');
      Writeln('  总数据大小: ' + FormatFloat('#,##0', SerializeResult.DataSize) + ' 字符');
      Writeln;
      Writeln('支持的类型包括：');
      Writeln('  ? 基本类型: Integer, Double, Currency, Boolean, string');
      Writeln('  ? 日期时间: TDate, TTime, TDateTime');
      Writeln('  ? 枚举类型: TEmployeeStatus, TDepartment, TPriority');
      Writeln('  ? 动态数组: array of Integer/Double/Boolean/string/record/enum');
      Writeln('  ? 嵌套记录: TAddress, TContactInfo');
      Writeln('  ? 匿名记录: EmergencyContacts, BoardMembers');
      Writeln('  ? 打包记录: TShortStringRecord, TFixedArrayRecord, TEdgeCasePackedRecord, TComplexPackedRecord');
      Writeln('  ? 短字符串: string[10..50]');
      Writeln('  ? 定长数组: array[0..N] of Integer/Double/Boolean');
      Writeln('  ? 多维数组: array[0..M, 0..N] of Double');
    end
    else
    begin
      Writeln('? 部分测试失败');
      if not SerializeResult.Success then
        Writeln('  序列化失败: ' + SerializeResult.ErrorMessage);
      if not DeserializeResult.Success then
        Writeln('  反序列化失败: ' + DeserializeResult.ErrorMessage);
      if not IntegrityResult.Success then
        Writeln('  数据完整性失败: ' + IntegrityResult.ErrorMessage);
    end;
    
  except
    on E: Exception do
    begin
      Writeln('测试程序异常: ' + E.Message);
      Writeln('异常类型: ' + E.ClassName);
    end;
  end;
  
  Writeln;
  Writeln('按回车键退出...');
  //Readln;
end.
