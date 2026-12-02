
#Requires AutoHotkey v2.0
#SingleInstance Force

Persistent()

; ==================================================
; AHK Task Scheduler V1.1.3
; Windows 定时任务管理器
;
; Version: V1.1.3
; 修复 ListView 单元格字体颜色
; 启用：绿色
; 禁用：红色
; 其他列：黑色
; ==================================================


; ==================================================
; Section 01 - 全局配置
; Global Configuration
; ==================================================

AppVersion := "V1.1.3"

; 文件路径
ConfigFile := A_ScriptDir "\TaskScheduler.ini"
LogFile := A_ScriptDir "\TaskScheduler.log"
StartupLink := A_Startup "\AHK_TaskScheduler.lnk"

; 任务数组
Tasks := []

; 正在编辑的任务索引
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

; 显示 GUI
MainGui.Show("AutoSize Center")

SetStatus("定时任务管理器正在运行")

; 每隔 1 秒执行一次定时检查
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

    ; 创建主窗口
    MainGui := Gui(, "AHK Task Scheduler " AppVersion)

    MainGui.SetFont("s10", "Microsoft YaHei UI")

    MainGui.MarginX := 12
    MainGui.MarginY := 12

    MainGui.AddText("xm w1000", "Windows 定时任务管理器 " AppVersion)

    ClockText := MainGui.AddText("xm w1000", "当前时间：")

    ; 创建三个标签页
    Tabs := MainGui.AddTab3(
        "xm w1000 h510",
        ["任务管理", "执行日志", "系统设置"]
    )


    ; ----------------------------------------------
    ; Tab 1 - 任务管理
    ; ----------------------------------------------

    Tabs.UseTab(1)

    TaskLV := MainGui.AddListView(
        "x25 y95 w970 r10 Grid -Multi NoSortHdr",
        ["状态", "任务名称", "执行时间", "执行周期",
         "目标网址", "上次执行", "执行结果"]
    )

    ; 设置各列宽度
    TaskLV.ModifyCol(1, 60)
    TaskLV.ModifyCol(2, 140)
    TaskLV.ModifyCol(3, 80)
    TaskLV.ModifyCol(4, 100)
    TaskLV.ModifyCol(5, 290)
    TaskLV.ModifyCol(6, 165)
    TaskLV.ModifyCol(7, 125)

    ; 双击任务进入编辑模式
    TaskLV.OnEvent("DoubleClick", EditTask)

    ; 初始化 ListView 自定义颜色
    InitListViewColors()

    ; 任务名称
    MainGui.AddText("x25 y+15", "任务名称：")

    NameEdit := MainGui.AddEdit(
        "x25 y+5 w970",
        "集思录投资日历"
    )

    ; 目标网址
    MainGui.AddText("x25 y+10", "目标网址：")

    UrlEdit := MainGui.AddEdit(
        "x25 y+5 w970",
        "https://www.jisilu.cn/data/calendar/"
    )

    ; 执行时间
    MainGui.AddText("x25 y+10", "执行时间（HH:mm）：")

    TimeEdit := MainGui.AddEdit("x25 y+5 w120", "09:00")

    ; 工作日选择
    WeekdayCheck := MainGui.AddCheckbox(
        "x+25 yp+3 Checked",
        "仅周一至周五执行"
    )

    ; 操作按钮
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
        "x25 y+10 w970 h350 ReadOnly -Wrap HScroll"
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

    ; 切换标签页时自动刷新日志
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
    MainGui.AddText("x25 y+25", "最大重试次数：")

    RetryEdit := MainGui.AddEdit(
        "x25 y+5 w120 Number",
        MaxRetries
    )

    ; 重试间隔
    MainGui.AddText("x25 y+15", "重试间隔（秒）：")

    IntervalEdit := MainGui.AddEdit(
        "x25 y+5 w120 Number",
        RetryInterval
    )

    ; 故障注入测试
    MainGui.AddText(
        "x25 y+25 w970",
        "测试功能 / Test Function"
    )

    FaultCheck := MainGui.AddCheckbox(
        "x25 y+10",
        "启用故障注入（模拟浏览器启动失败）"
    )

    FaultCheck.OnEvent("Click", ToggleFaultInjection)

    MainGui.AddText(
        "x25 y+10 w970",
        "注意：故障注入仅用于测试，正常使用时请关闭。"
    )

    MainGui.AddButton(
        "x25 y+20 w160 h35",
        "保存系统设置"
    ).OnEvent("Click", SaveSettings)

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
        "xm y620 w1000",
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

    ; 点击关闭按钮时隐藏窗口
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
    global NameEdit, UrlEdit, TimeEdit, WeekdayCheck

    TaskName := Trim(NameEdit.Value)
    TaskURL := Trim(UrlEdit.Value)
    TaskTime := Trim(TimeEdit.Value)

    ; 检查名称
    if (TaskName = "")
    {
        MsgBox("请输入任务名称。")
        return false
    }

    ; 检查网址
    if !RegExMatch(TaskURL, "i)^https?://\S+$")
    {
        MsgBox("请输入有效的 HTTP 或 HTTPS 网址。")
        return false
    }

    ; 检查时间格式
    if !RegExMatch(TaskTime, "^([01]\d|2[0-3]):[0-5]\d$")
    {
        MsgBox("时间格式错误，请使用 HH:mm，例如 09:00。")
        return false
    }

    return {
        Name: TaskName,
        URL: TaskURL,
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

    Task := {
        Name: InputData.Name,
        URL: InputData.URL,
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

    WriteLog("INFO", Task.Name, "添加任务")

    if Saved
        SetStatus("已添加任务：" Task.Name)
}


; --------------------------------------------------
; 4.3 双击任务进入编辑模式
; --------------------------------------------------

EditTask(Control, Row)
{
    global Tasks, EditingIndex
    global NameEdit, UrlEdit, TimeEdit, WeekdayCheck

    if (Row < 1 || Row > Tasks.Length)
        return

    EditingIndex := Row

    Task := Tasks[Row]

    NameEdit.Value := Task.Name
    UrlEdit.Value := Task.URL
    TimeEdit.Value := Task.Time

    WeekdayCheck.Value := Task.Weekdays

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

    ScheduleChanged := false

    ; 判断任务执行条件是否发生改变
    if (Task.URL != InputData.URL)
        ScheduleChanged := true

    if (Task.Time != InputData.Time)
        ScheduleChanged := true

    if (Task.Weekdays != InputData.Weekdays)
        ScheduleChanged := true

    ; 更新任务参数
    Task.Name := InputData.Name
    Task.URL := InputData.URL
    Task.Time := InputData.Time
    Task.Weekdays := InputData.Weekdays

    ; 如果执行条件发生变化
    ; 重置当天执行记录和重试状态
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

    ; 切换任务状态
    Task.Enabled := !Task.Enabled

    if Task.Enabled
    {
        State := "启用"
        Task.Result := "等待执行"
    }
    else
    {
        State := "禁用"

        ; 禁用任务时取消待执行的重试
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
    global NameEdit, UrlEdit, TimeEdit, WeekdayCheck

    EditingIndex := 0

    NameEdit.Value := ""
    UrlEdit.Value := ""
    TimeEdit.Value := "09:00"

    WeekdayCheck.Value := 1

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

    ; 禁止刷新过程中重复绘制
    TaskLV.Opt("-Redraw")

    try
    {
        TaskLV.Delete()

        for Task in Tasks
        {
            State := Task.Enabled ? "启用" : "禁用"

            Cycle := Task.Weekdays ? "周一至周五" : "每天"

            TaskLV.Add(
                "",
                State,
                Task.Name,
                Task.Time,
                Cycle,
                Task.URL,
                Task.LastRun,
                Task.Result
            )
        }

        ; 恢复选中行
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

        ; 强制刷新 ListView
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

    ; 保存线程原来的 Critical 状态
    PreviousCritical := A_IsCritical

    Critical("On")

    try
    {
        ; 统一读取当前时间
        Now := A_Now

        CurrentTime := FormatTime(Now, "HH:mm")
        CurrentDate := FormatTime(Now, "yyyy-MM-dd")
        CurrentDay := FormatTime(Now, "WDay")

        ClockText.Value := "当前时间：" FormatTime(Now, "yyyy-MM-dd HH:mm:ss")

        for Task in Tasks
        {
            ; 跳过禁用任务
            if !Task.Enabled
                continue

            ; 取消前一天遗留的重试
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

            ; 仅周一至周五执行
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

            ; 检查定时时间
            if (CurrentTime != Task.Time)
                continue

            ; 防止同一天重复触发
            if (Task.LastDate = CurrentDate)
                continue

            ; 保存原始触发日期
            Task.LastDate := CurrentDate

            Task.RetryCount := 0
            Task.NextRetry := ""

            ; 执行定时任务
            ExecuteTask(Task, true)
        }
    }
    catch Error as Err
    {
        WriteLog("ERROR", "SCHEDULER", Err.Message)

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
; 6.1 手动执行任务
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

        ; 记录执行时间
        Task.LastRun := FormatTime(
            A_Now,
            "yyyy-MM-dd HH:mm:ss"
        )

        try
        {
            ; 故障注入
            if FaultInjection
                throw Error("故障注入：模拟浏览器启动失败")

            ; 正常执行任务
            Run(Task.URL)
        }
        catch Error as Err
        {
            WriteLog(
                "ERROR",
                Task.Name,
                Format("{}失败：{}", ExecutionType, Err.Message)
            )

            ; 定时任务执行失败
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

        ; 定时执行成功
        if IsScheduled
        {
            Task.Result := "启动成功"

            Task.RetryCount := 0
            Task.NextRetry := ""
        }
        else
        {
            ; 手动执行成功
            ; 保留原有自动重试状态
            if (Task.NextRetry = "")
                Task.Result := "手动启动成功"
        }

        WriteLog(
            "SUCCESS",
            Task.Name,
            Format("{}：{}", ExecutionType, Task.URL)
        )

        Saved := SaveTasks()

        RefreshList()

        if Saved
            SetStatus("已提交启动请求：" Task.Name)

        TrayTip(
            "已提交打开网页的请求：" Task.Name,
            "AHK Task Scheduler"
        )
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

        ; 使用 Format 防止多行字符串拼接错误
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
        for Index, Task in Tasks
        {
            Section := "Task" Index

            IniWrite(Task.Name, ConfigFile, Section, "Name")

            IniWrite(Task.URL, ConfigFile, Section, "URL")

            IniWrite(Task.Time, ConfigFile, Section, "Time")

            IniWrite(Task.Weekdays, ConfigFile, Section, "Weekdays")

            IniWrite(Task.Enabled ? 1 : 0, ConfigFile, Section, "Enabled")

            IniWrite(Task.LastDate, ConfigFile, Section, "LastDate")

            IniWrite(Task.LastRun, ConfigFile, Section, "LastRun")

            IniWrite(Task.Result, ConfigFile, Section, "Result")

            IniWrite(Task.RetryCount, ConfigFile, Section, "RetryCount")

            IniWrite(Task.NextRetry, ConfigFile, Section, "NextRetry")
        }

        ; 最后保存任务数量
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
; 兼容 V1.0 / V1.1 / V1.1.1 / V1.1.2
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
                URL: IniRead(ConfigFile, Section, "URL", ""),
                Time: IniRead(ConfigFile, Section, "Time", "09:00"),
                Weekdays: IniRead(ConfigFile, Section, "Weekdays", "1") = "1",
                Enabled: IniRead(ConfigFile, Section, "Enabled", "1") = "1",
                LastDate: IniRead(ConfigFile, Section, "LastDate", ""),
                LastRun: IniRead(ConfigFile, Section, "LastRun", ""),
                Result: IniRead(ConfigFile, Section, "Result", "等待执行"),
                RetryCount: Integer(IniRead(ConfigFile, Section, "RetryCount", "0")),
                NextRetry: IniRead(ConfigFile, Section, "NextRetry", "")
            }

            if (Task.Name != "" && Task.URL != "")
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
        TaskName,
        Message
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
    ; 切换到执行日志页面
    if (Control.Value = 2)
        RefreshLog()

    ; 切换到任务管理页面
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
        ; 设置开机自动启动
        SetAutoStartup(StartupCheck.Value)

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
; 9.3 设置 Windows 登录自动启动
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
    SetTimer(CheckSchedule, 0)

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
; V1.1.3 核心修复模块
; ==================================================


; --------------------------------------------------
; 11.1 初始化 ListView 自定义绘制
; --------------------------------------------------

InitListViewColors()
{
    global TaskLV

    ; 关闭 ListView 的 Windows 视觉主题
    ; 避免主题覆盖自定义文字颜色

    DllCall(
        "UxTheme.dll\SetWindowTheme",
        "Ptr", TaskLV.Hwnd,
        "WStr", "",
        "WStr", "",
        "Int"
    )

    ; NM_CUSTOMDRAW = -12
    ;
    ; 使用 AHK v2 原生 OnNotify 接口
    ; 只监控当前 ListView

    TaskLV.OnNotify(
        -12,
        ListViewCustomDraw
    )

    ; 选中状态发生变化时重新绘制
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

    ; ----------------------------------------------
    ; Windows 绘制阶段常量
    ; ----------------------------------------------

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
    ;
    ; Windows COLORREF = 0x00BBGGRR
    ; ----------------------------------------------

    ; 启用：绿色 RGB #008000
    static ColorGreen := 0x00008000

    ; 禁用：红色 RGB #FF0000
    static ColorRed := 0x000000FF

    ; 默认：黑色 RGB #000000
    static ColorBlack := 0x00000000

    ; 普通背景：白色 RGB #FFFFFF
    static ColorWhite := 0x00FFFFFF

    ; 选中背景：浅蓝色 RGB #DCEBFF
    static ColorSelected := 0x00FFEBDC

    ; ----------------------------------------------
    ; NMLVCUSTOMDRAW 结构偏移量
    ; 兼容 32 位与 64 位 AutoHotkey
    ; ----------------------------------------------

    static DrawStageOffset := A_PtrSize = 8 ? 24 : 12

    static ItemSpecOffset := A_PtrSize = 8 ? 56 : 36

    static ItemStateOffset := A_PtrSize = 8 ? 64 : 40

    static TextColorOffset := A_PtrSize = 8 ? 80 : 48

    static BackColorOffset := A_PtrSize = 8 ? 84 : 52

    static SubItemOffset := A_PtrSize = 8 ? 88 : 56

    ; 检查指针
    if !lParam
        return CDRF_DODEFAULT

    ; 获取当前绘制阶段
    DrawStage := NumGet(
        lParam,
        DrawStageOffset,
        "UInt"
    )

    ; ----------------------------------------------
    ; Stage 1 - 整体绘制
    ; 请求逐行绘制通知
    ; ----------------------------------------------

    if (DrawStage = CDDS_PREPAINT)
        return CDRF_NOTIFYITEMDRAW

    ; ----------------------------------------------
    ; Stage 2 - 行绘制
    ; 请求逐列绘制通知
    ; ----------------------------------------------

    if (DrawStage = CDDS_ITEMPREPAINT)
    {
        ; 清除本次绘制的系统选中颜色标志
        ; 不改变真实的 ListView 选中状态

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

        ; Windows 列号从 0 开始
        Column := NumGet(
            lParam,
            SubItemOffset,
            "Int"
        )

        ; 防止数组索引越界
        if (Row < 1 || Row > Tasks.Length)
            return CDRF_DODEFAULT

        ; ------------------------------------------
        ; 默认设置
        ;
        ; 每个单元格都明确设置黑色
        ; 这是防止整行变色的关键
        ; ------------------------------------------

        TextColor := ColorBlack

        BackColor := ColorWhite

        ; ------------------------------------------
        ; 只有第一列设置状态颜色
        ; ------------------------------------------

        if (Column = 0)
        {
            if Tasks[Row].Enabled
                TextColor := ColorGreen
            else
                TextColor := ColorRed
        }

        ; ------------------------------------------
        ; 检查真实选中状态
        ;
        ; LVM_GETITEMSTATE = 0x102C
        ; LVIS_SELECTED = 0x0002
        ; ------------------------------------------

        ItemSelection := SendMessage(
            0x102C,
            Row - 1,
            0x0002,
            LV.Hwnd
        )

        IsSelected := ItemSelection & 0x0002

        ; 选中行使用浅蓝色背景
        if IsSelected
            BackColor := ColorSelected

        ; ------------------------------------------
        ; 清除系统选中绘制标志
        ; 避免 Windows 覆盖自定义文字颜色
        ; ------------------------------------------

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

        ; ------------------------------------------
        ; 写入当前单元格的字体颜色
        ; ------------------------------------------

        NumPut(
            "UInt",
            TextColor,
            lParam,
            TextColorOffset
        )

        ; ------------------------------------------
        ; 写入当前单元格的背景颜色
        ; ------------------------------------------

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
; 11.3 ListView 选中状态发生变化
; --------------------------------------------------

TaskSelectionChanged(LV, Row, Selected)
{
    ; 当选中行改变时重新绘制列表
    RedrawTaskList()
}


; --------------------------------------------------
; 11.4 强制重新绘制 ListView
; --------------------------------------------------

RedrawTaskList()
{
    global TaskLV

    ; InvalidateRect
    ;
    ; 将 ListView 客户区标记为需要重绘
    ; 不在当前回调中强制同步绘制
    ; 避免递归触发自定义绘制通知

    DllCall(
        "User32.dll\InvalidateRect",
        "Ptr", TaskLV.Hwnd,
        "Ptr", 0,
        "Int", 1,
        "Int"
    )
}


; ==================================================
; End of Script
; AHK Task Scheduler V1.1.3
; ==================================================
