
#Requires AutoHotkey v2.0
#SingleInstance Force

; ==========================================
; AHK 定时任务管理器 V1.0
; ==========================================

Persistent()

; 配置文件路径
ConfigFile := A_ScriptDir "\TaskScheduler.ini"

; 存储所有定时任务
Tasks := []

; ==========================================
; 1. 创建 GUI 窗口
; ==========================================

MainGui := Gui(, "AHK 定时任务管理器 V1.0")
MainGui.SetFont("s10", "Microsoft YaHei UI")
MainGui.BackColor := "F5F5F5"

MainGui.AddText("xm w850", "Windows 定时任务管理器")

ClockText := MainGui.AddText(
    "xm w850",
    "当前时间：" FormatTime(A_Now, "yyyy-MM-dd HH:mm:ss")
)

; ==========================================
; 2. 创建任务列表
; ==========================================

TaskLV := MainGui.AddListView(
    "xm w850 r12 Grid -Multi",
    ["状态", "任务名称", "执行时间", "执行周期",
     "目标网址", "上次执行"]
)

TaskLV.ModifyCol(1, 60)
TaskLV.ModifyCol(2, 130)
TaskLV.ModifyCol(3, 80)
TaskLV.ModifyCol(4, 100)
TaskLV.ModifyCol(5, 280)
TaskLV.ModifyCol(6, 180)

; ==========================================
; 3. 创建任务输入区域
; ==========================================

MainGui.AddText("xm y+20", "任务名称：")

NameEdit := MainGui.AddEdit(
    "xm w850",
    "集思录投资日历"
)

MainGui.AddText("xm y+10", "目标网址：")

UrlEdit := MainGui.AddEdit(
    "xm w850",
    "https://www.jisilu.cn/data/calendar/"
)

MainGui.AddText("xm y+10", "执行时间（HH:mm）：")

TimeEdit := MainGui.AddEdit("xm w120", "09:00")

WeekdayCheck := MainGui.AddCheckbox(
    "x+25 yp+3 Checked",
    "仅周一至周五执行"
)

; ==========================================
; 4. 创建操作按钮
; ==========================================

MainGui.AddButton(
    "xm y+20 w130 h35", "添加任务"
).OnEvent("Click", AddTask)

MainGui.AddButton(
    "x+10 w130 h35", "删除任务"
).OnEvent("Click", DeleteTask)

MainGui.AddButton(
    "x+10 w130 h35", "启用 / 禁用"
).OnEvent("Click", ToggleTask)

MainGui.AddButton(
    "x+10 w130 h35", "立即执行"
).OnEvent("Click", RunNow)

MainGui.AddButton(
    "x+10 w130 h35", "隐藏窗口"
).OnEvent("Click", HideWindow)

MainGui.AddButton(
    "x+10 w100 h35", "退出程序"
).OnEvent("Click", (*) => ExitApp())

StatusText := MainGui.AddText(
    "xm y+15 w850",
    "状态：定时任务管理器正在运行"
)

; ==========================================
; 5. 设置窗口关闭行为
; ==========================================

; 点击右上角 X 时隐藏窗口，而不是退出
MainGui.OnEvent("Close", HideWindow)

; ==========================================
; 6. 创建系统托盘菜单
; ==========================================

A_TrayMenu.Delete()

A_TrayMenu.Add(
    "显示任务管理器",
    (*) => MainGui.Show()
)

A_TrayMenu.Add(
    "隐藏任务管理器",
    HideWindow
)

A_TrayMenu.Add()

A_TrayMenu.Add(
    "退出程序",
    (*) => ExitApp()
)

A_TrayMenu.Default := "显示任务管理器"
A_TrayMenu.ClickCount := 2

A_IconTip := "AHK 定时任务管理器"

; ==========================================
; 7. 加载配置并启动程序
; ==========================================

LoadTasks()
RefreshList()

; 关键代码：显示 GUI 窗口
MainGui.Show("AutoSize Center")

; 每隔 1 秒检查时间
SetTimer(CheckSchedule, 1000)

; 立即检查一次
CheckSchedule()

; ==========================================
; 8. 添加任务
; ==========================================

AddTask(*)
{
    global Tasks, NameEdit, UrlEdit
    global TimeEdit, WeekdayCheck, StatusText

    TaskName := Trim(NameEdit.Value)
    TaskURL := Trim(UrlEdit.Value)
    TaskTime := Trim(TimeEdit.Value)

    ; 检查任务名称
    if (TaskName = "")
    {
        MsgBox("请输入任务名称。")
        return
    }

    ; 检查网址
    if !RegExMatch(TaskURL, "i)^https?://\S+$")
    {
        MsgBox("请输入有效的 HTTP 或 HTTPS 网址。")
        return
    }

    ; 检查时间格式
    if !RegExMatch(
        TaskTime,
        "^([01]\d|2[0-3]):[0-5]\d$"
    )
    {
        MsgBox("请输入正确的时间，例如 09:00。")
        return
    }

    ; 创建任务对象
    Task := {
        Name: TaskName,
        URL: TaskURL,
        Time: TaskTime,
        Weekdays: WeekdayCheck.Value,
        Enabled: true,
        LastDate: "",
        LastRun: ""
    }

    Tasks.Push(Task)

    SaveTasks()
    RefreshList()

    StatusText.Value := "状态：已添加任务 - " TaskName
}

; ==========================================
; 9. 删除任务
; ==========================================

DeleteTask(*)
{
    global Tasks, TaskLV, StatusText

    Row := TaskLV.GetNext()

    if (Row = 0)
    {
        MsgBox("请先选择需要删除的任务。")
        return
    }

    Result := MsgBox(
        "确定删除任务：" Tasks[Row].Name "？",
        "删除确认",
        "YesNo Icon!"
    )

    if (Result != "Yes")
        return

    Tasks.RemoveAt(Row)

    SaveTasks()
    RefreshList()

    StatusText.Value := "状态：任务已删除"
}

; ==========================================
; 10. 启用或禁用任务
; ==========================================

ToggleTask(*)
{
    global Tasks, TaskLV, StatusText

    Row := TaskLV.GetNext()

    if (Row = 0)
    {
        MsgBox("请先选择任务。")
        return
    }

    Tasks[Row].Enabled := !Tasks[Row].Enabled

    SaveTasks()
    RefreshList()

    TaskLV.Modify(Row, "Select Focus")

    StatusText.Value := "状态：任务状态已更新"
}

; ==========================================
; 11. 立即执行任务
; ==========================================

RunNow(*)
{
    global Tasks, TaskLV

    Row := TaskLV.GetNext()

    if (Row = 0)
    {
        MsgBox("请先选择需要执行的任务。")
        return
    }

    ExecuteTask(Tasks[Row], false)
}

; ==========================================
; 12. 定时任务检查
; ==========================================

CheckSchedule()
{
    global Tasks, ClockText

    ; 读取同一个时间快照
    Now := A_Now

    CurrentTime := FormatTime(Now, "HH:mm")
    CurrentDate := FormatTime(Now, "yyyy-MM-dd")
    CurrentDay := FormatTime(Now, "WDay")

    ; 更新 GUI 时间
    ClockText.Value :=
        "当前时间：" FormatTime(
            Now, "yyyy-MM-dd HH:mm:ss"
        )

    for Task in Tasks
    {
        ; 跳过禁用任务
        if !Task.Enabled
            continue

        ; 跳过周末
        if (Task.Weekdays
            && (CurrentDay = 1 || CurrentDay = 7))
            continue

        ; 尚未到达执行时间
        if (CurrentTime != Task.Time)
            continue

        ; 防止同一天重复执行
        if (Task.LastDate = CurrentDate)
            continue

        ExecuteTask(Task, true)
    }
}

; ==========================================
; 13. 执行任务
; ==========================================

ExecuteTask(Task, IsScheduled := true)
{
    global StatusText

    try
    {
        ; 使用系统默认浏览器打开网址
        Run(Task.URL)

        ; 记录最近执行时间
        Task.LastRun := FormatTime(
            A_Now, "yyyy-MM-dd HH:mm:ss"
        )

        ; 仅定时执行时更新执行日期
        if IsScheduled
        {
            Task.LastDate := FormatTime(
                A_Now, "yyyy-MM-dd"
            )
        }

        SaveTasks()
        RefreshList()

        StatusText.Value :=
            "状态：已执行 - " Task.Name

        TrayTip(
            "已打开：" Task.Name,
            "AHK 定时任务管理器"
        )
    }
    catch Error as Err
    {
        StatusText.Value :=
            "状态：执行失败 - " Err.Message
    }
}

; ==========================================
; 14. 刷新任务列表
; ==========================================

RefreshList()
{
    global Tasks, TaskLV

    TaskLV.Delete()

    for Task in Tasks
    {
        TaskLV.Add(
            "",
            Task.Enabled ? "启用" : "禁用",
            Task.Name,
            Task.Time,
            Task.Weekdays ? "周一至周五" : "每天",
            Task.URL,
            Task.LastRun
        )
    }
}

; ==========================================
; 15. 保存任务到 INI 文件
; ==========================================

SaveTasks()
{
    global Tasks, ConfigFile

    IniWrite(
        Tasks.Length,
        ConfigFile,
        "General",
        "Count"
    )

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
    }
}

; ==========================================
; 16. 从 INI 文件加载任务
; ==========================================

LoadTasks()
{
    global Tasks, ConfigFile

    Count := Integer(
        IniRead(ConfigFile, "General", "Count", "0")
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
            LastRun: IniRead(ConfigFile, Section, "LastRun", "")
        }

        Tasks.Push(Task)
    }
}

; ==========================================
; 17. 隐藏窗口
; ==========================================

HideWindow(*)
{
    global MainGui

    MainGui.Hide()
}
