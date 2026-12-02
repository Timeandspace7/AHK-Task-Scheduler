
#Requires AutoHotkey v2.0
#SingleInstance Force

Persistent()

; ==================================================
; AHK Task Scheduler V1.1.4
; Windows 定时任务管理器
;
; 新增功能：
; 1. URL 网页任务
; 2. TEXT 文本提醒任务
; 3. 自定义提醒窗口
; 4. 多行文本保存与恢复
; 5. 非阻塞提醒机制
;
; 保留 V1.1.3 全部已有功能
; ==================================================


; ==================================================
; Section 01 - 全局配置
; Global Configuration
; ==================================================

AppVersion := "V1.1.4"

; 配置文件、日志文件及启动快捷方式
ConfigFile := A_ScriptDir "\TaskScheduler.ini"
LogFile := A_ScriptDir "\TaskScheduler.log"
StartupLink := A_Startup "\AHK_TaskScheduler.lnk"

; 任务数组
Tasks := []

; 保存当前所有提醒窗口
ReminderWindows := Map()

; 当前正在编辑的任务索引
EditingIndex := 0

; 默认重试参数
MaxRetries := 3
RetryInterval := 30

; 故障注入开关
FaultInjection := false


; ==================================================
; Section 02 - 程序初始化
; Initialization
; ==================================================

LoadSettings()
CreateGUI()
CreateTrayMenu()
LoadTasks()
RefreshList()

WriteLog("INFO", "SYSTEM", "程序启动 " AppVersion)

RefreshLog()

; 显示主窗口
MainGui.Show("AutoSize Center")

SetStatus("定时任务管理器正在运行")

; 每隔 1 秒检查任务
SetTimer(CheckSchedule, 1000)

; 启动时立即检查
CheckSchedule()


; ==================================================
; Section 03 - GUI 界面
; Graphical User Interface
; ==================================================

CreateGUI()
{
    global MainGui, ClockText, Tabs
    global TaskLV, NameEdit, UrlEdit, TimeEdit
    global WeekdayCheck, LogEdit, StartupCheck
    global RetryEdit, IntervalEdit, StatusText
    global AppVersion, StartupLink
    global MaxRetries, RetryInterval
    global ConfigFile, LogFile, FaultCheck
    global TypeDDL, ContentLabel

    ; 创建主窗口
    MainGui := Gui(, "AHK Task Scheduler " AppVersion)

    MainGui.SetFont("s10", "Microsoft YaHei UI")

    MainGui.MarginX := 12
    MainGui.MarginY := 12

    MainGui.AddText(
        "xm w1000",
        "Windows 定时任务管理器 " AppVersion
    )

    ClockText := MainGui.AddText(
        "xm w1000",
        "当前时间："
    )

    ; 创建三个标签页
    Tabs := MainGui.AddTab3(
        "xm w1000 h550",
        ["任务管理", "执行日志", "系统设置"]
    )


    ; ----------------------------------------------
    ; Tab 1 - 任务管理
    ; ----------------------------------------------

    Tabs.UseTab(1)

    TaskLV := MainGui.AddListView(
        "x25 y95 w970 r8 Grid -Multi NoSortHdr",
        ["状态", "任务名称", "任务类型", "执行时间",
         "执行周期", "任务内容", "上次执行", "执行结果"]
    )

    ; 设置各列宽度
    TaskLV.ModifyCol(1, 60)
    TaskLV.ModifyCol(2, 125)
    TaskLV.ModifyCol(3, 85)
    TaskLV.ModifyCol(4, 75)
    TaskLV.ModifyCol(5, 95)
    TaskLV.ModifyCol(6, 250)
    TaskLV.ModifyCol(7, 160)
    TaskLV.ModifyCol(8, 120)

    ; 双击任务进入编辑模式
    TaskLV.OnEvent("DoubleClick", EditTask)

    ; 初始化 ListView 自定义颜色
    InitListViewColors()


    ; ----------------------------------------------
    ; 任务名称
    ; ----------------------------------------------

    MainGui.AddText("x25 y+15", "任务名称：")

    NameEdit := MainGui.AddEdit(
        "x25 y+5 w970",
        "集思录投资日历"
    )


    ; ----------------------------------------------
    ; 任务类型
    ; ----------------------------------------------

    MainGui.AddText("x25 y+10", "任务类型：")

    TypeDDL := MainGui.AddDropDownList(
        "x25 y+5 w220 Choose1",
        ["打开网页", "文本提醒"]
    )

    TypeDDL.OnEvent("Change", TaskTypeChanged)


    ; ----------------------------------------------
    ; 任务内容
    ; URL 或提醒文本
    ; ----------------------------------------------

    ContentLabel := MainGui.AddText(
        "x25 y+10 w970",
        "目标网址："
    )

    UrlEdit := MainGui.AddEdit(
        "x25 y+5 w970 r3 WantReturn",
        "https://www.jisilu.cn/data/calendar/"
    )


    ; ----------------------------------------------
    ; 执行时间
    ; ----------------------------------------------

    MainGui.AddText(
        "x25 y+10",
        "执行时间（HH:mm）："
    )

    TimeEdit := MainGui.AddEdit(
        "x25 y+5 w120",
        "09:00"
    )

    WeekdayCheck := MainGui.AddCheckbox(
        "x+25 yp+3 Checked",
        "仅周一至周五执行"
    )


    ; ----------------------------------------------
    ; 操作按钮
    ; ----------------------------------------------

    MainGui.AddButton(
        "x25 y+20 w145 h32",
        "添加任务"
    ).OnEvent("Click", AddTask)

    MainGui.AddButton(
        "x+10 w145 h32",
        "保存修改"
    ).OnEvent("Click", UpdateTask)

    MainGui.AddButton(
        "x+10 w145 h32",
        "删除任务"
    ).OnEvent("Click", DeleteTask)

    MainGui.AddButton(
        "x+10 w145 h32",
        "启用 / 禁用"
    ).OnEvent("Click", ToggleTask)

    MainGui.AddButton(
        "x+10 w145 h32",
        "立即执行"
    ).OnEvent("Click", RunNow)

    MainGui.AddButton(
        "x+10 w145 h32",
        "清空输入"
    ).OnEvent("Click", ClearInput)


    ; ----------------------------------------------
    ; Tab 2 - 执行日志
    ; ----------------------------------------------

    Tabs.UseTab(2)

    MainGui.AddText(
        "x25 y95 w970",
        "任务执行日志 / Execution Log"
    )

    LogEdit := MainGui.AddEdit(
        "x25 y+10 w970 h390 ReadOnly -Wrap HScroll"
    )

    MainGui.AddButton(
        "x25 y+15 w145 h32",
        "刷新日志"
    ).OnEvent("Click", RefreshLog)

    MainGui.AddButton(
        "x+10 w145 h32",
        "打开日志文件"
    ).OnEvent("Click", OpenLog)

    MainGui.AddButton(
        "x+10 w145 h32",
        "清空日志"
    ).OnEvent("Click", ClearLog)

    MainGui.AddButton(
        "x+10 w145 h32",
        "打开程序目录"
    ).OnEvent("Click", OpenFolder)

    ; 切换标签页时自动刷新
    Tabs.OnEvent("Change", TabChanged)


    ; ----------------------------------------------
    ; Tab 3 - 系统设置
    ; ----------------------------------------------

    Tabs.UseTab(3)

    MainGui.AddText(
        "x25 y95 w970",
        "开机自动启动 / Startup"
    )

    StartupCheck := MainGui.AddCheckbox(
        "x25 y+15",
        "登录 Windows 后自动启动任务管理器"
    )

    StartupCheck.Value := FileExist(StartupLink) ? 1 : 0

    ; 最大重试次数
    MainGui.AddText(
        "x25 y+25",
        "最大重试次数："
    )

    RetryEdit := MainGui.AddEdit(
        "x25 y+5 w120 Number",
        MaxRetries
    )

    ; 重试间隔
    MainGui.AddText(
        "x25 y+15",
        "重试间隔（秒）："
    )

    IntervalEdit := MainGui.AddEdit(
        "x25 y+5 w120 Number",
        RetryInterval
    )

    ; 故障注入
    MainGui.AddText(
        "x25 y+25 w970",
        "测试功能 / Test Function"
    )

    FaultCheck := MainGui.AddCheckbox(
        "x25 y+10",
        "启用故障注入（模拟任务执行失败）"
    )

    FaultCheck.OnEvent(
        "Click",
        ToggleFaultInjection
    )

    MainGui.AddText(
        "x25 y+10 w970",
        "注意：故障注入同时作用于网页任务和文本提醒任务。"
    )

    MainGui.AddButton(
        "x25 y+20 w160 h35",
        "保存系统设置"
    ).OnEvent("Click", SaveSettings)

    ; 独立测试提醒窗口
    MainGui.AddButton(
        "x+15 w160 h35",
        "测试提醒窗口"
    ).OnEvent("Click", TestReminder)

    MainGui.AddText(
        "x25 y+20 w970",
        "配置文件：" ConfigFile
    )

    MainGui.AddText(
        "x25 y+10 w970",
        "日志文件：" LogFile
    )


    ; ----------------------------------------------
    ; 公共状态栏
    ; ----------------------------------------------

    Tabs.UseTab()

    StatusText := MainGui.AddText(
        "xm y660 w1000",
        "状态：正在初始化"
    )

    MainGui.AddButton(
        "xm y+15 w140 h32",
        "隐藏窗口"
    ).OnEvent("Click", HideWindow)

    MainGui.AddButton(
        "x+10 w140 h32",
        "退出程序"
    ).OnEvent("Click", ExitProgram)

    ; 点击右上角关闭按钮时隐藏窗口
    MainGui.OnEvent("Close", HideWindow)
}


; ==================================================
; Section 04 - 任务管理
; Task Management
; ==================================================


; --------------------------------------------------
; 4.1 读取并验证输入
; --------------------------------------------------

ReadTaskInput()
{
    global NameEdit, UrlEdit, TimeEdit
    global WeekdayCheck, TypeDDL

    TaskName := Trim(NameEdit.Value)
    TaskContent := Trim(UrlEdit.Value)
    TaskTime := Trim(TimeEdit.Value)

    ; 获取任务类型
    TaskType := TypeDDL.Value = 2 ? "TEXT" : "URL"

    ; 检查任务名称
    if (TaskName = "")
    {
        MsgBox("请输入任务名称。")
        return false
    }

    ; 检查任务内容
    if (TaskContent = "")
    {
        MsgBox("请输入任务内容。")
        return false
    }

    ; 仅网页任务需要检查网址格式
    if (TaskType = "URL")
    {
        if !RegExMatch(TaskContent, "i)^https?://\S+$")
        {
            MsgBox("请输入有效的 HTTP 或 HTTPS 网址。")
            return false
        }
    }

    ; 检查执行时间
    if !RegExMatch(TaskTime, "^([01]\d|2[0-3]):[0-5]\d$")
    {
        MsgBox("时间格式错误，请使用 HH:mm，例如 09:00。")
        return false
    }

    return {
        Name: TaskName,
        Type: TaskType,
        URL: TaskType = "URL" ? TaskContent : "",
        Message: TaskType = "TEXT" ? TaskContent : "",
        Time: TaskTime,
        Weekdays: WeekdayCheck.Value
    }
}


; --------------------------------------------------
; 4.2 添加任务
; --------------------------------------------------

AddTask(*)
{
    global Tasks, EditingIndex

    InputData := ReadTaskInput()

    if !InputData
        return

    ; 创建任务对象
    Task := {
        Name: InputData.Name,
        Type: InputData.Type,
        URL: InputData.URL,
        Message: InputData.Message,
        Time: InputData.Time,
        Weekdays: InputData.Weekdays,
        Enabled: true,
        LastDate: "",
        LastRun: "",
        Result: "等待执行",
        RetryCount: 0,
        NextRetry: ""
    }

    Tasks.Push(Task)

    EditingIndex := 0

    Saved := SaveTasks()

    RefreshList()

    WriteLog(
        "INFO",
        Task.Name,
        Format("添加任务，类型：{}", Task.Type)
    )

    if Saved
        SetStatus("已添加任务：" Task.Name)
}


; --------------------------------------------------
; 4.3 双击任务进入编辑模式
; --------------------------------------------------

EditTask(Control, Row)
{
    global Tasks, EditingIndex
    global NameEdit, UrlEdit, TimeEdit
    global WeekdayCheck, TypeDDL

    if (Row < 1 || Row > Tasks.Length)
        return

    EditingIndex := Row

    Task := Tasks[Row]

    NameEdit.Value := Task.Name
    TimeEdit.Value := Task.Time

    WeekdayCheck.Value := Task.Weekdays

    ; 恢复任务类型及内容
    if (Task.Type = "TEXT")
    {
        TypeDDL.Choose(2)
        UrlEdit.Value := Task.Message
    }
    else
    {
        TypeDDL.Choose(1)
        UrlEdit.Value := Task.URL
    }

    TaskTypeChanged()

    SetStatus("正在编辑任务：" Task.Name)
}


; --------------------------------------------------
; 4.4 保存任务修改
; --------------------------------------------------

UpdateTask(*)
{
    global Tasks, EditingIndex

    if (EditingIndex < 1 || EditingIndex > Tasks.Length)
    {
        MsgBox("请先双击需要编辑的任务。")
        return
    }

    InputData := ReadTaskInput()

    if !InputData
        return

    Task := Tasks[EditingIndex]

    OldName := Task.Name

    ; 判断任务执行条件是否发生变化
    ScheduleChanged := (
        Task.Type != InputData.Type
        || Task.URL != InputData.URL
        || Task.Message != InputData.Message
        || Task.Time != InputData.Time
        || Task.Weekdays != InputData.Weekdays
    )

    ; 更新任务属性
    Task.Name := InputData.Name
    Task.Type := InputData.Type
    Task.URL := InputData.URL
    Task.Message := InputData.Message
    Task.Time := InputData.Time
    Task.Weekdays := InputData.Weekdays

    ; 如果执行条件发生变化，重置执行状态
    if ScheduleChanged
    {
        Task.LastDate := ""
        Task.RetryCount := 0
        Task.NextRetry := ""

        Task.Result := Task.Enabled ? "等待执行" : "已禁用"
    }

    EditingIndex := 0

    Saved := SaveTasks()

    RefreshList()

    WriteLog(
        "INFO",
        Task.Name,
        Format("修改任务，原名称：{}", OldName)
    )

    if Saved
        SetStatus("任务修改已保存：" Task.Name)
}


; --------------------------------------------------
; 4.5 删除任务
; --------------------------------------------------

DeleteTask(*)
{
    global Tasks, TaskLV, EditingIndex

    Row := TaskLV.GetNext()

    if (Row = 0)
    {
        MsgBox("请先选择需要删除的任务。")
        return
    }

    TaskName := Tasks[Row].Name

    Answer := MsgBox(
        Format("确定删除任务：{}？", TaskName),
        "删除确认",
        "YesNo Icon!"
    )

    if (Answer != "Yes")
        return

    Tasks.RemoveAt(Row)

    EditingIndex := 0

    Saved := SaveTasks()

    RefreshList()

    WriteLog("INFO", TaskName, "删除任务")

    if Saved
        SetStatus("任务已删除：" TaskName)
}


; --------------------------------------------------
; 4.6 启用或禁用任务
; --------------------------------------------------

ToggleTask(*)
{
    global Tasks, TaskLV

    Row := TaskLV.GetNext()

    if (Row = 0)
    {
        MsgBox("请先选择需要操作的任务。")
        return
    }

    Task := Tasks[Row]

    Task.Enabled := !Task.Enabled

    if Task.Enabled
    {
        State := "启用"
        Task.Result := "等待执行"
    }
    else
    {
        State := "禁用"

        ; 取消待执行的重试
        Task.NextRetry := ""
        Task.RetryCount := 0
        Task.Result := "已禁用"
    }

    Saved := SaveTasks()

    RefreshList()

    WriteLog("INFO", Task.Name, State "任务")

    if Saved
        SetStatus(Format("{}：{}", Task.Name, State))
}


; --------------------------------------------------
; 4.7 清空输入
; --------------------------------------------------

ClearInput(*)
{
    global EditingIndex
    global NameEdit, UrlEdit, TimeEdit
    global WeekdayCheck, TypeDDL

    EditingIndex := 0

    NameEdit.Value := ""
    UrlEdit.Value := ""
    TimeEdit.Value := "09:00"

    WeekdayCheck.Value := 1

    TypeDDL.Choose(1)

    TaskTypeChanged()

    SetStatus("已清空输入")
}


; --------------------------------------------------
; 4.8 刷新任务列表
; --------------------------------------------------

RefreshList()
{
    global Tasks, TaskLV

    ; 保存当前选中行
    SelectedRow := TaskLV.GetNext()

    ; 暂停重绘
    TaskLV.Opt("-Redraw")

    try
    {
        TaskLV.Delete()

        for Task in Tasks
        {
            State := Task.Enabled ? "启用" : "禁用"

            Cycle := Task.Weekdays ? "周一至周五" : "每天"

            TypeName := Task.Type = "TEXT" ? "文本提醒" : "打开网页"

            Content := Task.Type = "TEXT" ? Task.Message : Task.URL

            ; 多行文本在列表中显示为单行
            Content := SingleLine(Content)

            TaskLV.Add(
                "",
                State,
                Task.Name,
                TypeName,
                Task.Time,
                Cycle,
                Content,
                Task.LastRun,
                Task.Result
            )
        }

        ; 恢复选中状态
        if (SelectedRow > 0 && SelectedRow <= Tasks.Length)
        {
            TaskLV.Modify(
                SelectedRow,
                "Select Focus"
            )
        }
    }
    finally
    {
        ; 恢复绘制
        TaskLV.Opt("+Redraw")

        RedrawTaskList()
    }
}


; ==================================================
; Section 05 - 定时调度
; Scheduler
; ==================================================

CheckSchedule()
{
    global Tasks, ClockText

    ; 保存原来的 Critical 状态
    PreviousCritical := A_IsCritical

    Critical("On")

    try
    {
        ; 获取统一的时间快照
        Now := A_Now

        CurrentTime := FormatTime(Now, "HH:mm")
        CurrentDate := FormatTime(Now, "yyyy-MM-dd")
        CurrentDay := FormatTime(Now, "WDay")

        ; 更新 GUI 时间
        ClockText.Value := "当前时间：" FormatTime(Now, "yyyy-MM-dd HH:mm:ss")

        for Task in Tasks
        {
            ; 跳过禁用任务
            if !Task.Enabled
                continue

            ; 取消前一天遗留的重试任务
            if (Task.NextRetry != "" && Task.LastDate != CurrentDate)
            {
                Task.NextRetry := ""
                Task.RetryCount := 0
                Task.Result := "重试已过期"

                SaveTasks()
                RefreshList()

                WriteLog(
                    "WARN",
                    Task.Name,
                    "取消跨日重试"
                )
            }

            ; 工作日判断
            ; 1 = 周日
            ; 7 = 周六
            if (Task.Weekdays && (CurrentDay = 1 || CurrentDay = 7))
                continue

            ; 优先处理等待重试的任务
            if (Task.NextRetry != "")
            {
                if (Now >= Task.NextRetry)
                    ExecuteTask(Task, true)

                continue
            }

            ; 检查是否到达定时时间
            if (CurrentTime != Task.Time)
                continue

            ; 防止当天重复执行
            if (Task.LastDate = CurrentDate)
                continue

            ; 记录原始触发日期
            Task.LastDate := CurrentDate

            Task.RetryCount := 0
            Task.NextRetry := ""

            ; 执行定时任务
            ExecuteTask(Task, true)
        }
    }
    catch Error as Err
    {
        WriteLog(
            "ERROR",
            "SCHEDULER",
            Err.Message
        )

        SetStatus("定时检查异常：" Err.Message)
    }
    finally
    {
        ; 恢复原来的 Critical 状态
        Critical(PreviousCritical)
    }
}


; ==================================================
; Section 06 - 任务执行
; Task Execution
; ==================================================


; --------------------------------------------------
; 6.1 手动执行
; --------------------------------------------------

RunNow(*)
{
    global Tasks, TaskLV

    Row := TaskLV.GetNext()

    if (Row = 0)
    {
        MsgBox("请先选择需要执行的任务。")
        return
    }

    Task := Tasks[Row]

    ExecuteTask(Task, false)
}


; --------------------------------------------------
; 6.2 执行任务
; --------------------------------------------------

ExecuteTask(Task, IsScheduled := true)
{
    global FaultInjection

    PreviousCritical := A_IsCritical

    Critical("On")

    try
    {
        ExecutionType := IsScheduled ? "定时执行" : "手动执行"

        Task.LastRun := FormatTime(
            A_Now,
            "yyyy-MM-dd HH:mm:ss"
        )

        try
        {
            ; 故障注入测试
            if FaultInjection
                throw Error("故障注入：模拟任务执行失败")

            ; 根据任务类型执行对应功能
            DispatchTask(Task)
        }
        catch Error as Err
        {
            WriteLog(
                "ERROR",
                Task.Name,
                Format("{}失败：{}", ExecutionType, Err.Message)
            )

            if IsScheduled
            {
                HandleRetry(Task)
            }
            else
            {
                ; 手动执行不改变自动重试计划
                if (Task.NextRetry = "")
                    Task.Result := "手动启动失败"
            }

            SaveTasks()
            RefreshList()

            SetStatus(
                Format("{}：{}", Task.Name, Err.Message)
            )

            return
        }

        ; 区分不同任务类型的成功状态
        SuccessText := Task.Type = "TEXT" ? "提醒已显示" : "启动成功"

        if IsScheduled
        {
            Task.Result := SuccessText

            Task.RetryCount := 0
            Task.NextRetry := ""
        }
        else
        {
            ; 保留正在等待的定时重试状态
            if (Task.NextRetry = "")
                Task.Result := "手动" SuccessText
        }

        ; 获取任务内容
        TaskContent := Task.Type = "TEXT" ? Task.Message : Task.URL

        ; 多行日志转为单行
        LogContent := SingleLine(TaskContent)

        WriteLog(
            "SUCCESS",
            Task.Name,
            Format("{} [{}]：{}", ExecutionType, Task.Type, LogContent)
        )

        Saved := SaveTasks()

        RefreshList()

        if Saved
            SetStatus(Format("{}：{}", SuccessText, Task.Name))

        ; 网页任务使用托盘通知
        ; 文本任务已经有独立提醒窗口
        if (Task.Type = "URL")
        {
            TrayTip(
                "已提交打开网页的请求：" Task.Name,
                "AHK Task Scheduler"
            )
        }
    }
    finally
    {
        Critical(PreviousCritical)
    }
}


; --------------------------------------------------
; 6.3 失败重试
; --------------------------------------------------

HandleRetry(Task)
{
    global MaxRetries, RetryInterval

    if (Task.RetryCount < MaxRetries)
    {
        Task.RetryCount += 1

        ; 计算下一次重试时间
        Task.NextRetry := DateAdd(
            A_Now,
            RetryInterval,
            "Seconds"
        )

        Task.Result := Format(
            "等待重试 {}/{}",
            Task.RetryCount,
            MaxRetries
        )

        Message := Format(
            "将在 {} 秒后执行第 {} 次重试",
            RetryInterval,
            Task.RetryCount
        )

        WriteLog(
            "WARN",
            Task.Name,
            Message
        )
    }
    else
    {
        Task.NextRetry := ""

        Task.Result := "重试失败"

        WriteLog(
            "ERROR",
            Task.Name,
            "已达到最大重试次数"
        )
    }
}


; --------------------------------------------------
; 6.4 任务分发
; Task Dispatcher
; --------------------------------------------------

DispatchTask(Task)
{
    switch Task.Type
    {
        ; 打开网页
        case "URL":

            Run(Task.URL)

        ; 显示文本提醒
        case "TEXT":

            ShowReminder(
                Task.Name,
                Task.Message
            )

        ; 未知任务类型
        default:

            throw Error("未知任务类型：" Task.Type)
    }
}


; ==================================================
; Section 07 - INI 配置文件
; Data Persistence
; ==================================================


; --------------------------------------------------
; 7.1 保存任务配置
; --------------------------------------------------

SaveTasks()
{
    global Tasks, ConfigFile

    try
    {
        ; 新建配置文件时使用 UTF-16
        ; 避免中文字符保存异常
        if !FileExist(ConfigFile)
        {
            FileAppend("", ConfigFile, "UTF-16")
        }

        for Index, Task in Tasks
        {
            Section := "Task" Index

            IniWrite(Task.Name, ConfigFile, Section, "Name")

            IniWrite(Task.Type, ConfigFile, Section, "Type")

            IniWrite(Task.URL, ConfigFile, Section, "URL")

            ; 对多行文本进行编码后保存
            IniWrite(
                EncodeMessage(Task.Message),
                ConfigFile,
                Section,
                "Message"
            )

            IniWrite(Task.Time, ConfigFile, Section, "Time")

            IniWrite(Task.Weekdays, ConfigFile, Section, "Weekdays")

            IniWrite(Task.Enabled ? 1 : 0, ConfigFile, Section, "Enabled")

            IniWrite(Task.LastDate, ConfigFile, Section, "LastDate")

            IniWrite(Task.LastRun, ConfigFile, Section, "LastRun")

            IniWrite(Task.Result, ConfigFile, Section, "Result")

            IniWrite(Task.RetryCount, ConfigFile, Section, "RetryCount")

            IniWrite(Task.NextRetry, ConfigFile, Section, "NextRetry")
        }

        ; 最后保存任务总数量
        IniWrite(
            Tasks.Length,
            ConfigFile,
            "General",
            "Count"
        )

        return true
    }
    catch Error as Err
    {
        WriteLog(
            "ERROR",
            "CONFIG",
            Err.Message
        )

        SetStatus("任务配置保存失败：" Err.Message)

        return false
    }
}


; --------------------------------------------------
; 7.2 加载任务配置
; 兼容 V1.0 至 V1.1.4
; --------------------------------------------------

LoadTasks()
{
    global Tasks, ConfigFile

    Tasks := []

    try
    {
        Count := Integer(
            IniRead(
                ConfigFile,
                "General",
                "Count",
                "0"
            )
        )

        Loop Count
        {
            Section := "Task" A_Index

            Task := {
                Name: IniRead(ConfigFile, Section, "Name", ""),
                Type: IniRead(ConfigFile, Section, "Type", "URL"),
                URL: IniRead(ConfigFile, Section, "URL", ""),
                Message: DecodeMessage(IniRead(ConfigFile, Section, "Message", "")),
                Time: IniRead(ConfigFile, Section, "Time", "09:00"),
                Weekdays: IniRead(ConfigFile, Section, "Weekdays", "1") = "1",
                Enabled: IniRead(ConfigFile, Section, "Enabled", "1") = "1",
                LastDate: IniRead(ConfigFile, Section, "LastDate", ""),
                LastRun: IniRead(ConfigFile, Section, "LastRun", ""),
                Result: IniRead(ConfigFile, Section, "Result", "等待执行"),
                RetryCount: Integer(IniRead(ConfigFile, Section, "RetryCount", "0")),
                NextRetry: IniRead(ConfigFile, Section, "NextRetry", "")
            }

            ; 兼容旧版本中没有 Type 字段的任务
            if (Task.Type = "")
                Task.Type := "URL"

            ; 跳过无效任务
            if (Task.Name = "")
                continue

            ; 网页任务必须有网址
            if (Task.Type = "URL" && Task.URL = "")
                continue

            ; 文本任务必须有提醒内容
            if (Task.Type = "TEXT" && Task.Message = "")
                continue

            ; 跳过未知任务类型
            if (Task.Type != "URL" && Task.Type != "TEXT")
                continue

            Tasks.Push(Task)
        }
    }
    catch Error as Err
    {
        MsgBox(
            "加载任务配置失败：" Err.Message
        )

        ExitApp()
    }
}


; ==================================================
; Section 08 - 执行日志
; Execution Log
; ==================================================


; --------------------------------------------------
; 8.1 写入日志
; --------------------------------------------------

WriteLog(Level, TaskName, Message)
{
    global LogFile

    Timestamp := FormatTime(
        A_Now,
        "yyyy-MM-dd HH:mm:ss"
    )

    LogLine := Format(
        "[{}] [{}] [{}] {}`r`n",
        Timestamp,
        Level,
        SingleLine(TaskName),
        SingleLine(Message)
    )

    try
    {
        FileAppend(
            LogLine,
            LogFile,
            "UTF-8"
        )
    }
    catch Error as Err
    {
        OutputDebug(
            "日志写入失败：" Err.Message
        )
    }
}


; --------------------------------------------------
; 8.2 刷新日志
; --------------------------------------------------

RefreshLog(*)
{
    global LogEdit, LogFile

    try
    {
        if FileExist(LogFile)
        {
            LogEdit.Value := FileRead(
                LogFile,
                "UTF-8"
            )
        }
        else
        {
            LogEdit.Value := "暂无日志记录。"
        }
    }
    catch Error as Err
    {
        SetStatus(
            "日志读取失败：" Err.Message
        )
    }
}


; --------------------------------------------------
; 8.3 打开日志文件
; --------------------------------------------------

OpenLog(*)
{
    global LogFile

    if !FileExist(LogFile)
    {
        MsgBox("日志文件尚未创建。")
        return
    }

    try
    {
        Run('notepad.exe "' LogFile '"')
    }
    catch Error as Err
    {
        MsgBox(
            "无法打开日志文件：" Err.Message
        )
    }
}


; --------------------------------------------------
; 8.4 清空日志
; --------------------------------------------------

ClearLog(*)
{
    global LogFile

    Answer := MsgBox(
        "确定清空全部日志？",
        "清空确认",
        "YesNo Icon!"
    )

    if (Answer != "Yes")
        return

    try
    {
        if FileExist(LogFile)
            FileDelete(LogFile)

        WriteLog(
            "INFO",
            "SYSTEM",
            "日志已清空"
        )

        RefreshLog()

        SetStatus("日志已清空")
    }
    catch Error as Err
    {
        MsgBox(
            "清空日志失败：" Err.Message
        )
    }
}


; --------------------------------------------------
; 8.5 标签页切换
; --------------------------------------------------

TabChanged(Control, *)
{
    if (Control.Value = 2)
        RefreshLog()

    if (Control.Value = 1)
        RedrawTaskList()
}


; --------------------------------------------------
; 8.6 打开程序目录
; --------------------------------------------------

OpenFolder(*)
{
    Run(A_ScriptDir)
}


; ==================================================
; Section 09 - 系统设置
; System Settings
; ==================================================


; --------------------------------------------------
; 9.1 加载系统设置
; --------------------------------------------------

LoadSettings()
{
    global ConfigFile
    global MaxRetries, RetryInterval

    try
    {
        MaxRetries := Integer(
            IniRead(
                ConfigFile,
                "Settings",
                "MaxRetries",
                "3"
            )
        )

        RetryInterval := Integer(
            IniRead(
                ConfigFile,
                "Settings",
                "RetryInterval",
                "30"
            )
        )

        if (MaxRetries < 0 || MaxRetries > 10)
            MaxRetries := 3

        if (RetryInterval < 1 || RetryInterval > 3600)
            RetryInterval := 30
    }
    catch
    {
        MaxRetries := 3
        RetryInterval := 30
    }
}


; --------------------------------------------------
; 9.2 保存系统设置
; --------------------------------------------------

SaveSettings(*)
{
    global ConfigFile
    global RetryEdit, IntervalEdit, StartupCheck
    global MaxRetries, RetryInterval

    if !RegExMatch(RetryEdit.Value, "^\d+$")
    {
        MsgBox("重试次数必须为整数。")
        return
    }

    if !RegExMatch(IntervalEdit.Value, "^\d+$")
    {
        MsgBox("重试间隔必须为整数。")
        return
    }

    NewRetries := Integer(RetryEdit.Value)

    NewInterval := Integer(IntervalEdit.Value)

    if (NewRetries < 0 || NewRetries > 10)
    {
        MsgBox("重试次数范围：0~10。")
        return
    }

    if (NewInterval < 1 || NewInterval > 3600)
    {
        MsgBox("重试间隔范围：1~3600 秒。")
        return
    }

    try
    {
        ; 设置登录自动启动
        SetAutoStartup(StartupCheck.Value)

        if !FileExist(ConfigFile)
            FileAppend("", ConfigFile, "UTF-16")

        IniWrite(
            NewRetries,
            ConfigFile,
            "Settings",
            "MaxRetries"
        )

        IniWrite(
            NewInterval,
            ConfigFile,
            "Settings",
            "RetryInterval"
        )

        MaxRetries := NewRetries

        RetryInterval := NewInterval

        WriteLog(
            "INFO",
            "SYSTEM",
            "系统设置已保存"
        )

        SetStatus("系统设置已保存")

        MsgBox("系统设置已保存。")
    }
    catch Error as Err
    {
        MsgBox(
            "保存系统设置失败：" Err.Message
        )
    }
}


; --------------------------------------------------
; 9.3 Windows 登录自动启动
; --------------------------------------------------

SetAutoStartup(Enabled)
{
    global StartupLink

    if Enabled
    {
        if A_IsCompiled
        {
            FileCreateShortcut(
                A_ScriptFullPath,
                StartupLink,
                A_ScriptDir
            )
        }
        else
        {
            FileCreateShortcut(
                A_AhkPath,
                StartupLink,
                A_ScriptDir,
                '"' A_ScriptFullPath '"'
            )
        }

        WriteLog(
            "INFO",
            "SYSTEM",
            "已启用登录自动启动"
        )
    }
    else
    {
        if FileExist(StartupLink)
            FileDelete(StartupLink)

        WriteLog(
            "INFO",
            "SYSTEM",
            "已禁用登录自动启动"
        )
    }
}


; --------------------------------------------------
; 9.4 故障注入开关
; --------------------------------------------------

ToggleFaultInjection(Control, *)
{
    global FaultInjection

    FaultInjection := Control.Value = 1

    if FaultInjection
    {
        WriteLog(
            "WARN",
            "SYSTEM",
            "故障注入已启用"
        )

        SetStatus(
            "测试模式：故障注入已启用"
        )
    }
    else
    {
        WriteLog(
            "INFO",
            "SYSTEM",
            "故障注入已关闭"
        )

        SetStatus(
            "正常模式：故障注入已关闭"
        )
    }
}


; ==================================================
; Section 10 - 窗口及系统托盘
; Window and System Tray
; ==================================================


; --------------------------------------------------
; 10.1 创建系统托盘菜单
; --------------------------------------------------

CreateTrayMenu()
{
    global AppVersion

    A_TrayMenu.Delete()

    A_TrayMenu.Add(
        "显示任务管理器",
        ShowWindow
    )

    A_TrayMenu.Add(
        "隐藏任务管理器",
        HideWindow
    )

    A_TrayMenu.Add()

    A_TrayMenu.Add(
        "测试提醒窗口",
        TestReminder
    )

    A_TrayMenu.Add(
        "打开程序目录",
        OpenFolder
    )

    A_TrayMenu.Add(
        "打开日志文件",
        OpenLog
    )

    A_TrayMenu.Add()

    A_TrayMenu.Add(
        "退出程序",
        ExitProgram
    )

    A_TrayMenu.Default := "显示任务管理器"

    A_TrayMenu.ClickCount := 2

    A_IconTip := "AHK Task Scheduler " AppVersion
}


; --------------------------------------------------
; 10.2 显示窗口
; --------------------------------------------------

ShowWindow(*)
{
    global MainGui

    MainGui.Show()

    RedrawTaskList()
}


; --------------------------------------------------
; 10.3 隐藏窗口
; --------------------------------------------------

HideWindow(*)
{
    global MainGui

    MainGui.Hide()
}


; --------------------------------------------------
; 10.4 更新状态栏
; --------------------------------------------------

SetStatus(Message)
{
    global StatusText

    StatusText.Value := "状态：" Message
}


; --------------------------------------------------
; 10.5 退出程序
; --------------------------------------------------

ExitProgram(*)
{
    global ReminderWindows

    ; 停止定时器
    SetTimer(CheckSchedule, 0)

    ; 关闭所有提醒窗口
    for WindowHwnd, ReminderGui in ReminderWindows
    {
        try
        {
            ReminderGui.Destroy()
        }
        catch
        {
            ; 单个窗口关闭失败不影响退出
        }
    }

    ReminderWindows.Clear()

    WriteLog(
        "INFO",
        "SYSTEM",
        "程序退出"
    )

    ExitApp()
}


; ==================================================
; Section 11 - ListView 自定义颜色
; ListView Custom Draw
;
; 保留 V1.1.3 已通过验收的绘制机制
; ==================================================


; --------------------------------------------------
; 11.1 初始化 ListView 自定义绘制
; --------------------------------------------------

InitListViewColors()
{
    global TaskLV

    ; 关闭 ListView 的 Windows 视觉主题
    DllCall(
        "UxTheme.dll\SetWindowTheme",
        "Ptr", TaskLV.Hwnd,
        "WStr", "",
        "WStr", "",
        "Int"
    )

    ; 注册 NM_CUSTOMDRAW
    TaskLV.OnNotify(
        -12,
        ListViewCustomDraw
    )

    ; 选中状态变化后重新绘制
    TaskLV.OnEvent(
        "ItemSelect",
        TaskSelectionChanged
    )
}


; --------------------------------------------------
; 11.2 ListView 自定义绘制回调
; --------------------------------------------------

ListViewCustomDraw(LV, lParam)
{
    global Tasks

    ; Windows 绘制阶段常量
    static CDDS_PREPAINT := 0x00000001

    static CDDS_ITEMPREPAINT := 0x00010001

    static CDDS_SUBITEM := 0x00020000

    static CDRF_DODEFAULT := 0x00000000

    static CDRF_NEWFONT := 0x00000002

    static CDRF_NOTIFYITEMDRAW := 0x00000020

    static CDRF_NOTIFYSUBITEMDRAW := 0x00000020

    static CDIS_SELECTED := 0x00000001


    ; ----------------------------------------------
    ; COLORREF 颜色定义
    ; Windows COLORREF = 0x00BBGGRR
    ; ----------------------------------------------

    ; 启用：绿色 RGB #008000
    static ColorGreen := 0x00008000

    ; 禁用：红色 RGB #FF0000
    static ColorRed := 0x000000FF

    ; 默认字体：黑色
    static ColorBlack := 0x00000000

    ; 普通背景：白色
    static ColorWhite := 0x00FFFFFF

    ; 选中背景：浅蓝色 RGB #DCEBFF
    static ColorSelected := 0x00FFEBDC


    ; ----------------------------------------------
    ; NMLVCUSTOMDRAW 数据结构偏移量
    ; 兼容 32 位及 64 位 AHK
    ; ----------------------------------------------

    static DrawStageOffset := A_PtrSize = 8 ? 24 : 12

    static ItemSpecOffset := A_PtrSize = 8 ? 56 : 36

    static ItemStateOffset := A_PtrSize = 8 ? 64 : 40

    static TextColorOffset := A_PtrSize = 8 ? 80 : 48

    static BackColorOffset := A_PtrSize = 8 ? 84 : 52

    static SubItemOffset := A_PtrSize = 8 ? 88 : 56

    if !lParam
        return CDRF_DODEFAULT

    DrawStage := NumGet(
        lParam,
        DrawStageOffset,
        "UInt"
    )


    ; ----------------------------------------------
    ; Stage 1 - 整体绘制
    ; ----------------------------------------------

    if (DrawStage = CDDS_PREPAINT)
        return CDRF_NOTIFYITEMDRAW


    ; ----------------------------------------------
    ; Stage 2 - 行绘制
    ; ----------------------------------------------

    if (DrawStage = CDDS_ITEMPREPAINT)
    {
        ItemState := NumGet(
            lParam,
            ItemStateOffset,
            "UInt"
        )

        ; 清除系统选中绘制标志
        ItemState := ItemState & ~CDIS_SELECTED

        NumPut(
            "UInt",
            ItemState,
            lParam,
            ItemStateOffset
        )

        return CDRF_NOTIFYSUBITEMDRAW
    }


    ; ----------------------------------------------
    ; Stage 3 - 单元格绘制
    ; ----------------------------------------------

    if (DrawStage = (CDDS_ITEMPREPAINT | CDDS_SUBITEM))
    {
        ; Windows 行号从 0 开始
        ; AHK 数组索引从 1 开始
        Row := NumGet(
            lParam,
            ItemSpecOffset,
            "UPtr"
        ) + 1

        Column := NumGet(
            lParam,
            SubItemOffset,
            "Int"
        )

        ; 防止数组越界
        if (Row < 1 || Row > Tasks.Length)
            return CDRF_DODEFAULT

        ; 每个单元格默认使用黑色字体
        TextColor := ColorBlack

        BackColor := ColorWhite

        ; 仅第一列设置状态颜色
        if (Column = 0)
        {
            if Tasks[Row].Enabled
                TextColor := ColorGreen
            else
                TextColor := ColorRed
        }

        ; 获取真实选中状态
        ItemSelection := SendMessage(
            0x102C,
            Row - 1,
            0x0002,
            LV.Hwnd
        )

        IsSelected := ItemSelection & 0x0002

        if IsSelected
            BackColor := ColorSelected

        ; 清除系统选中绘制标志
        ItemState := NumGet(
            lParam,
            ItemStateOffset,
            "UInt"
        )

        ItemState := ItemState & ~CDIS_SELECTED

        NumPut(
            "UInt",
            ItemState,
            lParam,
            ItemStateOffset
        )

        ; 写入字体颜色
        NumPut(
            "UInt",
            TextColor,
            lParam,
            TextColorOffset
        )

        ; 写入背景颜色
        NumPut(
            "UInt",
            BackColor,
            lParam,
            BackColorOffset
        )

        return CDRF_NEWFONT
    }

    return CDRF_DODEFAULT
}


; --------------------------------------------------
; 11.3 ListView 选中状态变化
; --------------------------------------------------

TaskSelectionChanged(LV, Row, Selected)
{
    RedrawTaskList()
}


; --------------------------------------------------
; 11.4 强制重新绘制 ListView
; --------------------------------------------------

RedrawTaskList()
{
    global TaskLV

    DllCall(
        "User32.dll\InvalidateRect",
        "Ptr", TaskLV.Hwnd,
        "Ptr", 0,
        "Int", 1,
        "Int"
    )
}


; ==================================================
; Section 12 - 文本提醒功能
; Text Reminder
;
; V1.1.4 核心新增模块
; ==================================================


; --------------------------------------------------
; 12.1 任务类型变化
; --------------------------------------------------

TaskTypeChanged(*)
{
    global TypeDDL, ContentLabel

    if (TypeDDL.Value = 2)
    {
        ContentLabel.Value := "提醒文本（支持多行）："
    }
    else
    {
        ContentLabel.Value := "目标网址："
    }
}


; --------------------------------------------------
; 12.2 创建独立提醒窗口
; --------------------------------------------------

ShowReminder(ReminderTitle, ReminderMessage)
{
    global ReminderWindows

    ; 创建独立置顶窗口
    ; 不依附于主窗口
    ReminderGui := Gui(
        "+AlwaysOnTop -MinimizeBox -MaximizeBox",
        ReminderTitle
    )

    ReminderGui.BackColor := "F5F8FC"

    ReminderGui.MarginX := 25

    ReminderGui.MarginY := 20

    try
    {
        ; ------------------------------------------
        ; 提醒标题
        ; ------------------------------------------

        ReminderGui.SetFont(
            "s22 Bold c2878C8",
            "Microsoft YaHei UI"
        )

        ReminderGui.AddText(
            "xm w420 Center",
            ReminderTitle
        )


        ; ------------------------------------------
        ; 当前时间
        ; ------------------------------------------

        ReminderGui.SetFont(
            "s10 Norm c666666",
            "Microsoft YaHei UI"
        )

        ReminderGui.AddText(
            "xm y+12 w420 Center",
            FormatTime(A_Now, "yyyy-MM-dd HH:mm:ss")
        )


        ; ------------------------------------------
        ; 提醒正文
        ; ------------------------------------------

        ReminderGui.SetFont(
            "s16 Norm c222222",
            "Microsoft YaHei UI"
        )

        ReminderGui.AddEdit(
            "xm y+25 w420 r5 ReadOnly -TabStop",
            ReminderMessage
        )


        ; ------------------------------------------
        ; 确认按钮
        ; ------------------------------------------

        ReminderGui.SetFont(
            "s12 Norm c222222",
            "Microsoft YaHei UI"
        )

        ConfirmButton := ReminderGui.AddButton(
            "xm y+20 w420 h42 Default",
            "确认 / OK"
        )

        ; 保存窗口句柄
        WindowHwnd := ReminderGui.Hwnd

        ; 保存 GUI 对象
        ReminderWindows[WindowHwnd] := ReminderGui

        ; 点击确认按钮
        ConfirmButton.OnEvent(
            "Click",
            (*) => CloseReminder(WindowHwnd, "用户确认")
        )

        ; 点击右上角关闭按钮
        ReminderGui.OnEvent(
            "Close",
            (*) => CloseReminder(WindowHwnd, "用户关闭")
        )

        ; 按 ESC 关闭窗口
        ReminderGui.OnEvent(
            "Escape",
            (*) => CloseReminder(WindowHwnd, "ESC关闭")
        )

        ; 显示提醒窗口
        ; Gui.Show 不会等待用户关闭窗口
        ReminderGui.Show("AutoSize Center")

        ; 默认焦点设置到确认按钮
        ConfirmButton.Focus()
    }
    catch Error as Err
    {
        ; 清理创建失败的提醒窗口
        WindowHwnd := ReminderGui.Hwnd

        if ReminderWindows.Has(WindowHwnd)
            ReminderWindows.Delete(WindowHwnd)

        ReminderGui.Destroy()

        throw Err
    }


    ; ----------------------------------------------
    ; 播放 Windows 系统提示音
    ; ----------------------------------------------

    try
    {
        DllCall(
            "User32.dll\MessageBeep",
            "UInt", 0x40,
            "Int"
        )
    }
    catch Error as Err
    {
        ; 声音播放失败不影响提醒功能
        WriteLog(
            "WARN",
            ReminderTitle,
            "提示音播放失败：" Err.Message
        )
    }
}


; --------------------------------------------------
; 12.3 关闭指定提醒窗口
; --------------------------------------------------

CloseReminder(WindowHwnd, Reason := "用户关闭")
{
    global ReminderWindows

    if !ReminderWindows.Has(WindowHwnd)
        return

    ReminderGui := ReminderWindows[WindowHwnd]

    ReminderTitle := ReminderGui.Title

    ; 从提醒窗口管理器中删除
    ReminderWindows.Delete(WindowHwnd)

    ; 销毁窗口
    ReminderGui.Destroy()

    ; 记录用户确认或关闭事件
    WriteLog(
        "INFO",
        ReminderTitle,
        "提醒窗口：" Reason
    )
}


; --------------------------------------------------
; 12.4 测试提醒窗口
; --------------------------------------------------

TestReminder(*)
{
    try
    {
        ShowReminder(
            "喝水提醒",
            "今日喝水！`n`n记得补充水分，起来活动一下。"
        )

        WriteLog(
            "INFO",
            "SYSTEM",
            "测试提醒窗口"
        )

        SetStatus("测试提醒窗口已显示")
    }
    catch Error as Err
    {
        MsgBox(
            "提醒窗口创建失败：" Err.Message
        )
    }
}


; ==================================================
; Section 13 - 文本处理辅助函数
; Text Utility
; ==================================================


; --------------------------------------------------
; 13.1 编码多行文本
;
; INI 文件不能直接保存普通多行字段
; 因此需要对换行及特殊字符进行编码
; --------------------------------------------------

EncodeMessage(Message)
{
    ; 首先编码百分号
    Message := StrReplace(Message, "%", "%25")

    ; 编码回车
    Message := StrReplace(Message, "`r", "%0D")

    ; 编码换行
    Message := StrReplace(Message, "`n", "%0A")

    ; 编码制表符
    Message := StrReplace(Message, "`t", "%09")

    ; 编码双引号
    Message := StrReplace(Message, Chr(34), "%22")

    ; 编码单引号
    Message := StrReplace(Message, Chr(39), "%27")

    ; 编码空格
    Message := StrReplace(Message, " ", "%20")

    return Message
}


; --------------------------------------------------
; 13.2 解码多行文本
; 注意：百分号必须最后恢复
; --------------------------------------------------

DecodeMessage(Message)
{
    Message := StrReplace(Message, "%0D", "`r")

    Message := StrReplace(Message, "%0A", "`n")

    Message := StrReplace(Message, "%09", "`t")

    Message := StrReplace(Message, "%22", Chr(34))

    Message := StrReplace(Message, "%27", Chr(39))

    Message := StrReplace(Message, "%20", " ")

    Message := StrReplace(Message, "%25", "%")

    return Message
}


; --------------------------------------------------
; 13.3 多行文本转换为单行
; 用于 ListView 和日志
; --------------------------------------------------

SingleLine(Message)
{
    Message := StrReplace(Message, "`r`n", " / ")

    Message := StrReplace(Message, "`n", " / ")

    Message := StrReplace(Message, "`r", " / ")

    return Message
}


; ==================================================
; End of Script
;
; AHK Task Scheduler V1.1.4
; ==================================================
