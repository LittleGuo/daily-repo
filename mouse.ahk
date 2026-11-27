#Requires AutoHotkey v2.0

; ==============================================================================
; 1. 初始化设置与全局变量
; ==============================================================================
SetCapsLockState "AlwaysOff"

; 定义一个全局变量来记录软件 Fn 层的状态
global isFnLayerActive := false

; ==============================================================================
; 2. OSD (On-Screen Display) 多屏悬浮窗设置
; ==============================================================================

; 用数组来存储所有屏幕的 GUI 对象和 Text 控件引用
global osdGuis := []
global osdTexts := []

; 获取当前系统的显示器总数
monitorCount := MonitorGetCount()

; 遍历所有显示器，为每个显示器创建一个独立的 OSD 窗口
loop monitorCount {
    guiObj := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20")
    guiObj.BackColor := "Black"
    WinSetTransparent(180, guiObj)
    guiObj.SetFont("s12 c00FF00 bold", "Consolas")

    textObj := guiObj.Add("Text", "Center w150", "")

    ; 将创建好的对象推入数组保存
    osdGuis.Push(guiObj)
    osdTexts.Push(textObj)
}

; 封装刷新 UI 的函数：遍历所有屏幕并同步状态
UpdateOSD() {
    global isFnLayerActive, osdGuis, osdTexts
    capsState := GetKeyState("CapsLock", "T")

    ; 1. 状态机逻辑判定，决定要显示的文字
    displayText := ""
    if (capsState and isFnLayerActive) {
        displayText := "[ Fn + CAPS ]"
    } else if (capsState) {
        displayText := "[ CAPS ]"
    } else if (isFnLayerActive) {
        displayText := "[ Fn ]"
    }

    ; 2. 如果都没有激活，隐藏所有窗口并退出
    if (displayText == "") {
        for guiObj in osdGuis {
            guiObj.Hide()
        }
        return
    }

    ; 3. 如果需要显示，则遍历更新所有屏幕
    loop osdGuis.Length {
        ; 获取当前循环的 GUI 和 Text 对象
        guiObj := osdGuis[A_Index]
        textObj := osdTexts[A_Index]

        ; 更新文字
        textObj.Value := displayText

        ; 获取当前屏幕的绝对边界坐标 (Left, Top, Right, Bottom)
        MonitorGet(A_Index, &Left, &Top, &Right, &Bottom)

        ; 计算当前屏幕的宽度
        monitorWidth := Right - Left

        ; 核心坐标计算：当前屏幕的左边界 + (当前屏幕宽度 // 2) - 控件宽度的一半(75)
        posX := Left + (monitorWidth // 2) - 75

        ; Y坐标直接取当前屏幕的顶部边界（无论屏幕是横是竖，或者是高低不平的摆放）
        posY := Top

        guiObj.Show("NoActivate x" posX " y" posY)
    }
}

; ==============================================================================
; 3. 鼠标映射
; ==============================================================================
XButton1::MButton
XButton2:: Send "{LCtrl down}{LWin down}{LCtrl up}{LWin up}"
CapsLock::EscToVim()
; ==============================================================================
; 4. 全局键盘基础映射
; ==============================================================================
; --- CapsLock 的 Dual Role (短按 Esc，长按 Ctrl) ---
*Tab::
{
    Send "{Blind}{LCtrl down}"
    KeyWait "Tab"
    Send "{Blind}{LCtrl up}"

    if (A_PriorKey == "Tab") {
        Send "{Tab}"
    }
}

; --- Right Ctrl 切换大小写 ---
*F1::
{
    SetCapsLockState !GetKeyState("CapsLock", "T")
    UpdateOSD()
}

; ==============================================================================
; 5. 软件 Fn 层逻辑
; ==============================================================================

; --- 定义逻辑 Fn 键的开关 (这里使用 Right Alt，您可以改成 F13 等) ---
*AppsKey::
{
    global isFnLayerActive
    isFnLayerActive := !isFnLayerActive ; 翻转 Fn 状态
    UpdateOSD()                         ; 刷新屏幕 OSD
}

; --- Fn 层映射区域 ---
; #HotIf 类似于 C++ 里的条件编译宏，只有 isFnLayerActive 为 true 时，下面的热键才生效
#HotIf isFnLayerActive
1::F1
2::F2
3::F3
4::F4
5::F5
6::F6
7::F7
8::F8
9::F9
0::F10
-::F11
=::F12
#HotIf ; 关闭条件区域

; ==============================================================================
; 终极 SpaceFn 层 (支持 Shift / Ctrl 等修饰键无缝穿透)
; ==============================================================================

; 1. 空格键的底层拦截与状态机
; 加上 * 号，意味着即使你按住 Shift/Ctrl 时按空格，也会走进这个逻辑
*Space::
{
    KeyWait "Space"

    ; 核心逻辑：如果按住空格期间，没有敲击过其他任何键 (A_PriorKey 依然是 Space)
    ; 说明这是一次纯粹的输入空格意图，此时发送空格信号。{Blind} 保证 Shift+空格 依然有效
    if (A_PriorKey == "Space") {
        Send "{Blind}{Space}"
    }
}

; 2. 定义 Space 虚拟层
; 当系统检测到物理空格键 (P = Physical) 处于被按下状态时，以下映射生效
#HotIf GetKeyState("Space", "P")

; * 号允许你在按住 Space 的同时按下 Ctrl/Shift
; {Blind} 会把你的 Ctrl/Shift 状态无缝传递给发送出去的方向键
*h:: Send "{Blind}{Left}"
*j:: Send "{Blind}{Down}"
*k:: Send "{Blind}{Up}"
*l:: Send "{Blind}{Right}"
*n:: Send "{Blind}{Home}"
*m:: Send "{Blind}{End}"
*Backspace:: Send "{Blind}^{Space}"
*F5:: Send "{Blind}+{F5}"
*p:: Send '{Blind}{"}{0}{p}'
*f:: Send "{Blind}{Tab}"
*g:: Send "{Blind}!g"
*w:: Send "{Blind}^{Tab}"
*o:: Send "{Blind}!o"
*e:: Send "{Blind}{AppsKey}"
*q:: Send "{Blind}!+o"
*i:: Send "{Blind}^+f"

*`:: Send "{Blind}{~}"
*1:: Send "{Blind}{!}"
*2:: Send "{Blind}{@}"
*3:: Send "{Blind}{#}"
*4:: Send "{Blind}{$}"
*5:: Send "{Blind}{%}"
*6:: Send "{Blind}{^}"
*7:: Send "{Blind}{&}"
*8:: Send "{Blind}{*}"
*9:: Send "{Blind}{(}"
*0:: Send "{Blind}{)}"
*-:: Send "{Blind}{_}"
*=:: Send "{Blind}{+}"

*[:: Send "{Blind}{{}"
*]:: Send "{Blind}{}}"

*;:: Send "{Blind}{:}"
*':: Send '{Blind}{"}'

*,:: Send "{Blind}{<}"
*.:: Send "{Blind}{>}"
*/:: Send "{Blind}{?}"
*\:: Send "{Blind}{|}"

#HotIf ; 关闭虚拟层

; ==============================================================================
; 带鱼屏极简分屏 (包含 DWM 真实边框计算)
; ==============================================================================

; 【新增】自定义辅助函数：通过 dwmapi.dll 动态获取不可见边框厚度
GetWindowBorders(hwnd, &offLeft, &offTop, &offRight, &offBottom) {
    ; DWMWA_EXTENDED_FRAME_BOUNDS 的常量值为 9
    ; 在 AHK v2 中分配一块 16 字节的内存充当 RECT 结构体
    rect := Buffer(16, 0)

    ; 调用 DwmGetWindowAttribute (返回 HRESULT)
    hr := DllCall("dwmapi\DwmGetWindowAttribute"
        , "Ptr", hwnd         ; hwnd
        , "UInt", 9           ; dwAttribute
        , "Ptr", rect         ; pvAttribute (指向 RECT 的指针)
        , "UInt", 16          ; cbAttribute (sizeof(RECT))
        , "HRESULT")

    if (hr == 0) { ; S_OK
        ; 解析 RECT 结构体里的可视边界
        vLeft := NumGet(rect, 0, "Int")
        vTop := NumGet(rect, 4, "Int")
        vRight := NumGet(rect, 8, "Int")
        vBottom := NumGet(rect, 12, "Int")

        ; 获取 WinMove/WinGetPos 眼中的逻辑边界
        WinGetPos(&lLeft, &lTop, &lW, &lH, hwnd)
        lRight := lLeft + lW
        lBottom := lTop + lH

        ; 动态计算补偿值（空气墙的厚度）
        offLeft := vLeft - lLeft
        offTop := vTop - lTop
        offRight := lRight - vRight
        offBottom := lBottom - vBottom
    } else {
        ; 兜底：如果调用失败（比如极少数不使用 DWM 框架的自绘老程序），采用通用补偿值
        offLeft := 7, offTop := 0, offRight := 7, offBottom := 7
    }
}

; 自定义辅助函数：通过窗口中心点判断它在哪个显示器上
GetMonitorIndexFromWindow(hwnd) {
    WinGetPos(&X, &Y, &W, &H, hwnd)
    CX := X + (W // 2)
    CY := Y + (H // 2)

    loop MonitorGetCount() {
        MonitorGet(A_Index, &Left, &Top, &Right, &Bottom)
        if (CX >= Left && CX <= Right && CY >= Top && CY <= Bottom) {
            return A_Index
        }
    }
    return MonitorGetPrimary()
}

; 核心分屏函数
SnapWindow(col, row, colSpan, rowSpan) {
    activeHwnd := WinExist("A")
    if (!activeHwnd)
        return

    if (WinGetMinMax(activeHwnd) == 1) {
        WinRestore(activeHwnd)
    }

    monitorIndex := GetMonitorIndexFromWindow(activeHwnd)
    MonitorGetWorkArea(monitorIndex, &Left, &Top, &Right, &Bottom)

    WorkWidth := Right - Left
    WorkHeight := Bottom - Top

    W3 := WorkWidth // 3
    H2 := WorkHeight // 2

    TargetX := Left + (col - 1) * W3
    TargetY := Top + (row - 1) * H2
    TargetW := colSpan * W3
    TargetH := rowSpan * H2

    ; =========================================================
    ; 【调用 DWM API 动态补偿边框】
    ; =========================================================
    GetWindowBorders(activeHwnd, &offL, &offT, &offR, &offB)

    TargetX := TargetX - offL
    TargetY := TargetY - offT
    TargetW := TargetW + offL + offR
    TargetH := TargetH + offT + offB

    WinMove(TargetX, TargetY, TargetW, TargetH, activeHwnd)
}

; --- 绑定快捷键：LCtrl (<^) + LAlt (<!) + 小键盘数字 (Numpad) ---

; 【顶层 7 8 9】 (1/3 宽，1/2 高)
<^<!7:: SnapWindow(1, 1, 1, 1)  ; 左上角
<^<!8:: SnapWindow(2, 1, 1, 1)  ; 中上位置
<^<!9:: SnapWindow(3, 1, 1, 1)  ; 右上角

; 【中层 4 5 6】 (1/3 宽，列全高)
<^<!4:: SnapWindow(1, 1, 1, 2)  ; 左侧整列
<^<!5:: SnapWindow(2, 1, 1, 2)  ; 中间整列
<^<!6:: SnapWindow(3, 1, 1, 2)  ; 右侧整列

; 【底层 1 2 3】 (1/3 宽，1/2 高)
<^<!1:: SnapWindow(1, 2, 1, 1)  ; 左下角
<^<!2:: SnapWindow(2, 2, 1, 1)  ; 中下位置
<^<!3:: SnapWindow(3, 2, 1, 1)  ; 右下角
<^<!0:: SnapWindow(2, 1, 2, 2)  ; 右下角

; 定义浏览器组，方便后续如果换浏览器可以直接在这里添加
GroupAdd "GeminiBrowsers", "Gemini ahk_exe chrome.exe"
GroupAdd "GeminiBrowsers", "Gemini ahk_exe msedge.exe"
GroupAdd "GeminiBrowsers", "DeepSeek ahk_exe chrome.exe"
GroupAdd "GeminiBrowsers", "DeepSeek ahk_exe msedge.exe"
; GroupAdd "GeminiBrowsers", "Gemini ahk_exe firefox.exe" ; 如果用 Firefox 可以取消注释
GroupAdd "GeminiBrowsers", "ahk_exe codebuddy.exe"
; 只在激活的 Gemini 标签页窗口中生效
#HotIf WinActive("ahk_group GeminiBrowsers")

; 使用 $ 前缀强制使用键盘钩子，防止 Send 发送的按键再次触发自身导致死循环
$Enter:: {
    Send("+{Enter}")
}

$^Enter:: {
    Send("{Enter}")
}

#HotIf

; ==============================================================================
; 6. Windows Terminal: Esc / CapsLock 退出插入模式时顺便把输入法切成英文
; ==============================================================================
; 判"要不要切"（读状态）是输入法相关的：
;   状态码类 IMC_GETOPENSTATUS(0x5) == 1 ：微信输入法、搜狗、讯飞
;   转换码类 IMC_GETCONVERSIONMODE(0x1) & 1 ：微软拼音、小狼毫(Rime)
; 换输入法时只改 ImeIsChinese() 那一行。
; 怎么切（执行）是通用的：Ctrl+Space 是 Windows 系统级"开关输入法"热键，
; 任何输入法都认；万一没生效再退回直接改 open status（微信输入法可用）。
; 诊断：Ctrl+Alt+I 显示 open/conv，调通后可删掉最后一段。

$Esc::EscToVim()

EscToVim() {
    hwnd := WinActive("A")
    isCN := WinActive("ahk_exe WindowsTerminal.exe") ? ImeIsChinese(hwnd) : 0
    Send "{Esc}"                        ; 组字时这一下会被输入法吃掉，正好取消拼音
    if isCN {                           ; 刚才确实是中文模式
        ImeToEnglish(hwnd)
        Send "{Esc}"                    ; 补一下，保证 Vim 真的回到普通模式
    }
}

; 读状态：cmd 5 = open status，cmd 1 = 转换码；读不到返回 -1
ImeMode(hwnd, cmd) {
    def := DllCall("imm32\ImmGetDefaultIMEWnd", "Ptr", hwnd, "Ptr")
    val := 0
    if !def
        return -1
    if !DllCall("SendMessageTimeoutW", "Ptr", def, "UInt", 0x283, "Ptr", cmd, "Ptr", 0, "UInt", 0, "UInt", 500, "Ptr*", &val, "Ptr")
        return -1
    return val
}

; 微信输入法：open==1 就是中文。换微软拼音/小狼毫时把这行改成 (ImeMode(hwnd, 1) & 1)
ImeIsChinese(hwnd) => (ImeMode(hwnd, 5) == 1) ? 1 : 0

ImeToEnglish(hwnd) {
    Send "{LCtrl down}"
    Sleep 10
    Send "{Space}"
    Sleep 10
    Send "{LCtrl up}"
    Sleep 50
    if !ImeIsChinese(hwnd)
        return
    ; Ctrl+Space 没生效 -> 直接改 open status（只对微信输入法这类"状态码"输入法有效）
    def := DllCall("imm32\ImmGetDefaultIMEWnd", "Ptr", hwnd, "Ptr")
    if def
        DllCall("SendMessageTimeoutW", "Ptr", def, "UInt", 0x283, "Ptr", 6, "Ptr", 0, "UInt", 0, "UInt", 500, "Ptr*", 0, "Ptr")
}

^!i:: {
    hwnd := WinActive("A")
    ToolTip WinGetProcessName(hwnd) "  open=" ImeMode(hwnd, 5) "  conv=" ImeMode(hwnd, 1)
    SetTimer () => ToolTip(), -4000
}
