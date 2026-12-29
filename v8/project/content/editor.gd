extends Control
## Local working copy only. The adapter writes to disk and applies changes on next boot.
const Metal = preload("res://showcase/bay/console/metal.gd")
const KeyFace = preload("res://showcase/bay/console/instruments/key_face.gd")
const INK = Color("0b1317")
const PANEL = Color("131f25")
const DARK = Color("0e191e")
const LINE = Color("35474f")
const GOLD = Color("ffc675")
const TEXT = Color("f2f2eb")
const DIM = Color("9aafb3")
const MINT = Color("92d6bc")
const RED = Color("ff9682")
const KIND = {"number":"数值", "int":"整数", "text":"文字", "json":"JSON", "enum":"枚举", "bool":"开关", "readonly":"只读"}

var adapter
var rows := {}
var terms := {}
var groups := {}
var saved := {}
var changes := {}
var dirty := {}
var invalid := {}
var group := ""
var section := ""
var filter := 0
var result: Array[String] = []
var per_page := 10
var page := 0
var selected := ""
var hover := -1
var editing := false
var before_edit := {}
var syncing := false
var status := ""
var failure := false
var prompting := ""
var old_auto := true

var face := SystemFont.new()
var code := SystemFont.new()
var styles := {}
var header := Control.new()
var plate := Control.new()
var keys := {}
var warning := ""
var buttons := {}
var categories := ItemList.new()
var sections := ItemList.new()
var query := LineEdit.new()
var table := Control.new()
var source := TextEdit.new()
var original := TextEdit.new()
var body := TextEdit.new()
var number := LineEdit.new()
var choice := OptionButton.new()
var issue := Label.new()
var shield := ColorRect.new()
var dialog := Panel.new()
var prompt := Label.new()
var left: Rect2
var center: Rect2
var right: Rect2

func setup(data):
    adapter = data
    auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
    old_auto = get_tree().auto_accept_quit
    get_tree().auto_accept_quit = false
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for row in adapter.rows():
        var id := str(row.id)
        rows[id] = row
        if not groups.has(row.group): groups[row.group] = {}
        groups[row.group][row.section] = true
        terms[id] = " ".join([row.group, row.section, row.label, id, row.hint, _format(row, row.value)]).to_lower()
    if adapter.has_method("warning"): warning = adapter.warning()
    saved = adapter.values().duplicate(true)
    changes = saved.duplicate(true)
    _build()
    resized.connect(_layout)
    _layout()
    _categories()
    _find()

func _exit_tree():
    if adapter != null: get_tree().auto_accept_quit = old_auto

func _notification(what):
    if what == NOTIFICATION_WM_CLOSE_REQUEST and adapter != null:
        _request("quit")

func _box(fill: Color, border: Color) -> StyleBoxFlat:
    var b := StyleBoxFlat.new()
    b.bg_color = fill
    b.border_color = border
    b.set_border_width_all(1)
    b.content_margin_left = 9
    b.content_margin_right = 9
    b.content_margin_top = 6
    b.content_margin_bottom = 6
    return b

func _add(node: Control, key: String, parent: Control = self):
    node.name = key
    parent.add_child(node)
    node.add_theme_font_override("font", face)
    node.add_theme_font_size_override("font_size", 16)
    node.add_theme_color_override("font_color", TEXT)

func _button(key: String, title: String, callback: Callable, parent: Control = self):
    var b := Button.new()
    _add(b, key, parent)
    buttons[key] = b
    b.text = title
    b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
    b.pressed.connect(callback)
    _style_button(b, key == "Save" or key == "Confirm")

func _style_button(b: Button, active: bool):
    b.add_theme_stylebox_override("normal", styles.active if active else styles.normal)
    for state in ["hover", "pressed", "focus", "disabled"]:
        b.add_theme_stylebox_override(state, styles[state])
    b.add_theme_color_override("font_color", INK if active else TEXT)
    b.add_theme_color_override("font_focus_color", INK if active else TEXT)
    b.add_theme_color_override("font_hover_color", TEXT)
    b.add_theme_color_override("font_pressed_color", GOLD)
    b.add_theme_color_override("font_disabled_color", Color("718589"))

func _field(node: Control, key: String):
    _add(node, key)
    node.add_theme_stylebox_override("normal", styles.input)
    node.add_theme_stylebox_override("read_only", styles.read_only)
    node.add_theme_stylebox_override("focus", styles.focus)
    node.add_theme_color_override("font_readonly_color", TEXT)
    node.add_theme_color_override("caret_color", GOLD)
    node.add_theme_color_override("selection_color", Color("476274"))
    if node is TextEdit:
        node.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
        node.context_menu_enabled = true
        node.selecting_enabled = true
        node.editable = node == body
        node.add_theme_constant_override("line_spacing", 2)
        node.add_theme_font_size_override("font_size", 15 if node == source else 16)
    if node == number or node == body:
        node.focus_entered.connect(_begin_edit)
        node.focus_exited.connect(_end_edit)

func _build():
    face.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
    face.font_weight = 540
    code.font_names = PackedStringArray(["Bahnschrift", "Consolas"])
    code.font_weight = 650
    styles = {
        "normal": _box(Color("1a2a30"), LINE), "active": _box(GOLD, GOLD),
        "hover": _box(Color("30444c"), DIM), "pressed": _box(Color("403425"), GOLD),
        "disabled": _box(DARK, Color("29353a")), "input": _box(INK, LINE),
        "read_only": _box(DARK, Color("273941")), "focus": _box(Color.TRANSPARENT, GOLD)
    }
    _add(header, "Header")
    header.mouse_filter = MOUSE_FILTER_IGNORE
    Metal.skin(header, false)
    _add(plate, "Lettering", header)
    plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    plate.draw.connect(_header)
    plate.tooltip_text = warning
    for list in [categories, sections]:
        _add(list, "Groups" if list == categories else "Sections")
        list.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
        list.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        list.add_theme_stylebox_override("selected", styles.pressed)
        list.add_theme_stylebox_override("selected_focus", styles.pressed)
        list.add_theme_stylebox_override("hovered", styles.hover)
        list.add_theme_color_override("font_selected_color", GOLD)
        list.add_theme_constant_override("v_separation", 8)
        list.add_theme_constant_override("h_separation", 6)
        list.add_theme_constant_override("line_separation", 4)
        list.add_theme_color_override("guide_color", Color.TRANSPARENT)
        list.mouse_default_cursor_shape = CURSOR_POINTING_HAND
    categories.item_selected.connect(_choose_group)
    sections.item_selected.connect(_choose_section)
    _button("Clear", "清空筛选", _clear_filters)
    _button("Back", "返回主菜单", _request.bind("leave"))
    _button("Save", "保存修改", _save)
    buttons.Save.tooltip_text = "保存所有分类的修改    Ctrl+S"
    for key in ["Save", "Back"]:
        var cap := KeyFace.new()
        var btn: Button = buttons[key]
        btn.add_child(cap)
        cap.attach(btn, "b2-3" if key == "Save" else "b1-1", btn.text, "")
        keys[key] = cap
    _button("ResetAll", "全部恢复默认", _request.bind("reset"))
    for i in 3: _button("Filter"+str(i), ["全部", "已覆盖", "未保存"][i], _set_filter.bind(i))
    _button("Prev", "上一页", _turn.bind(-1))
    _button("Next", "下一页", _turn.bind(1))
    _button("Revert", "撤销本项修改", _revert_one)
    _button("Reset", "本项恢复默认", _reset_one)
    _button("Copy", "复制 ID", _copy_id)
    buttons.Copy.add_theme_font_size_override("font_size", 14)
    _field(query, "Search")
    query.placeholder_text = "搜索字段、原文、路径或 ID"
    query.clear_button_enabled = true
    query.text_changed.connect(func(_s): _find())
    query.text_submitted.connect(func(_s): table.grab_focus())
    _field(source, "Source")
    _field(original, "Default")
    _field(number, "Number")
    _field(body, "Body")
    _add(choice, "Choice")
    choice.fit_to_longest_item = false
    _style_button(choice, false)
    choice.get_popup().add_theme_font_override("font", face)
    choice.get_popup().add_theme_font_size_override("font_size", 16)
    choice.item_selected.connect(_choice)
    number.text_changed.connect(_change_text)
    number.text_submitted.connect(func(_s): number.release_focus())
    body.text_changed.connect(func(): _change_text(body.text))
    _add(issue, "Message")
    issue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    issue.clip_text = true
    issue.add_theme_font_size_override("font_size", 14)
    _add(table, "Results")
    table.clip_contents = true
    table.focus_mode = FOCUS_ALL
    table.draw.connect(_draw_table)
    table.gui_input.connect(_table_input)
    table.mouse_exited.connect(_hover.bind(-1))
    _add(shield, "Blocker")
    shield.color = Color("03090de0")
    shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shield.hide()
    _add(dialog, "Confirmation", shield)
    dialog.add_theme_stylebox_override("panel", _box(PANEL, GOLD))
    _add(prompt, "Question", dialog)
    prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    prompt.add_theme_font_size_override("font_size", 18)
    _button("Cancel", "取消", _cancel, dialog)
    _button("Discard", "放弃修改", _discard, dialog)
    _button("Confirm", "保存并返回", _confirm, dialog)
    buttons.Filter1.tooltip_text = "查看所有分类中覆盖默认内容的项目"
    buttons.Filter2.tooltip_text = "查看所有分类中尚未保存的项目"

func _categories():
    categories.clear()
    categories.add_item("全部分类")
    categories.set_item_metadata(0, "")
    for key in groups:
        var i := categories.add_item(key)
        categories.set_item_metadata(i, key)
        if group == key: categories.select(i)
    if group == "": categories.select(0)
    categories.ensure_current_is_visible()
    _sections()

func _sections():
    sections.clear()
    sections.add_item("全部对象")
    sections.set_item_metadata(0, "")
    var keys := {}
    for key in groups:
        if group == "" or key == group: keys.merge(groups[key])
    for key in keys:
        var i := sections.add_item(str(key))
        sections.set_item_metadata(i, key)
        sections.set_item_tooltip(i, str(key))
        if section == key: sections.select(i)
    if section == "": sections.select(0)
    sections.ensure_current_is_visible()

func _choose_group(i: int):
    group = categories.get_item_metadata(i)
    section = ""
    _sections()
    _find()

func _choose_section(i: int):
    section = sections.get_item_metadata(i)
    _find()

func _set_filter(value: int):
    # Counts in the footer are global. Show the full set on the first click.
    if value != 0:
        group = ""
        section = ""
        query.text = ""
        _categories()
    filter = value
    _find()

func _clear_filters():
    group = ""
    section = ""
    filter = 0
    query.text = ""
    _categories()
    _find()

func locate(id: String) -> bool:
    if not rows.has(id): return false
    group = rows[id].group
    section = rows[id].section
    query.text = ""
    filter = 0
    _categories()
    _find(id)
    return true

func _matches(id: String, words: PackedStringArray) -> bool:
    var row: Dictionary = rows[id]
    if group != "" and row.group != group: return false
    if section != "" and row.section != section: return false
    if filter == 1 and not changes.has(id): return false
    if filter == 2 and not dirty.has(id): return false
    for word in words:
        if word in terms[id]: continue
        if changes.has(id) and word in _format(row, changes[id]).to_lower(): continue
        return false
    return true

func _find(target := ""):
    result.clear()
    var words := query.text.strip_edges().to_lower().split(" ", false)
    var captions: Array[String] = []
    for id in rows:
        if not _matches(id, words): continue
        if rows[id].group == "游戏文字": captions.append(id)
        else: result.append(id)
    result.append_array(captions)
    var idx := maxi(0, result.find(target))
    page = idx / per_page
    _select("" if result.is_empty() else result[idx])

func _turn(delta: int):
    var dest := page + delta
    if dest < 0 or dest * per_page >= result.size(): return
    page = dest
    _select(result[page * per_page])

func _hover(i: int):
    if hover == i: return
    hover = i
    table.mouse_default_cursor_shape = CURSOR_POINTING_HAND if i >= 0 else CURSOR_ARROW
    table.tooltip_text = ""
    if i >= 0:
        var row: Dictionary = rows[result[i]]
        table.tooltip_text = str(row.label).left(250) + "\n" + row.id
    table.queue_redraw()

func _table_input(e: InputEvent):
    if e is InputEventMouse:
        var idx := page * per_page + floori(e.position.y * per_page / table.size.y)
        _hover(idx if idx < result.size() else -1)
        if e is InputEventMouseButton and e.pressed:
            match e.button_index:
                MOUSE_BUTTON_WHEEL_UP: _turn(-1)
                MOUSE_BUTTON_WHEEL_DOWN: _turn(1)
                MOUSE_BUTTON_LEFT:
                    if hover >= 0:
                        _select(result[hover])
                        if e.double_click: _focus_value()
            table.accept_event()
    elif e is InputEventKey and e.pressed and selected != "":
        match e.keycode:
            KEY_PAGEUP: _turn(-1)
            KEY_PAGEDOWN: _turn(1)
            KEY_UP, KEY_DOWN:
                var idx := clampi(result.find(selected) + (1 if e.keycode == KEY_DOWN else -1), 0, result.size()-1)
                page = idx / per_page
                _select(result[idx])
            KEY_ENTER, KEY_KP_ENTER: _focus_value()
            _: return
        table.accept_event()

func _focus_value():
    if number.visible:
        number.grab_focus()
        number.select_all()
    elif body.visible: body.grab_focus()
    elif choice.visible: choice.grab_focus()

func _format(row: Dictionary, value, pretty := false) -> String:
    if row.kind == "bool": return "开启" if value else "关闭"
    if row.kind == "enum" and int(value) >= 0 and int(value) < row.options.size():
        return str(row.options[int(value)])
    if value is Array:
        var raw := JSON.stringify(value)
        if pretty and raw.length() > 35:
            var lines := PackedStringArray()
            for item in value: lines.append(JSON.stringify(item))
            return "[\n  " + ",\n  ".join(lines) + "\n]"
        return raw
    if value is Dictionary: return JSON.stringify(value, "  " if pretty else "", false)
    return str(value)

func _same(a, b) -> bool:
    if (a is float or a is int) and (b is float or b is int): return a == b
    if a is Dictionary or a is Array:
        if typeof(a) != typeof(b) or a.size() != b.size(): return false
        if a is Dictionary:
            for key in a:
                if not b.has(key) or not _same(a[key], b[key]): return false
        else:
            for i in a.size():
                if not _same(a[i], b[i]): return false
        return true
    return is_same(a, b) or (typeof(a) == typeof(b) and a == b)

func _select(id: String):
    _end_edit()
    _hover(-1)
    selected = id
    syncing = true
    var empty := id == ""
    for control in [source, original, issue, buttons.Revert, buttons.Reset, buttons.Copy]:
        control.visible = not empty
    number.hide()
    body.hide()
    choice.hide()
    if not empty:
        var row: Dictionary = rows[id]
        var value = changes.get(id, row.value)
        source.text = row.hint
        source.tooltip_text = id
        original.text = _format(row, row.value, true)
        var raw: String = invalid[id].raw if invalid.has(id) else _format(row, value, true)
        if row.kind in ["int", "number"]:
            number.editable = warning.is_empty()
            number.text = raw
            number.show()
        elif row.kind in ["bool", "enum"]:
            choice.disabled = not warning.is_empty()
            choice.clear()
            for opt in (["关闭", "开启"] if row.kind == "bool" else row.options):
                choice.add_item(str(opt))
            choice.select(int(value))
            choice.show()
        else:
            body.editable = row.kind != "readonly" and warning.is_empty()
            body.text = raw
            body.clear_undo_history()
            body.show()
        for box in [source, original, body]:
            box.set_caret_line(0)
            box.set_caret_column(0)
            box.scroll_vertical = 0
            box.deselect()
    syncing = false
    _refresh()

func _begin_edit():
    if editing or syncing or selected == "" or not warning.is_empty() or rows[selected].kind == "readonly": return
    editing = true
    before_edit = {"value":changes.get(selected, rows[selected].value), "error":invalid.get(selected)}

func _end_edit():
    editing = false
    before_edit.clear()

func _undo_entry():
    var previous := before_edit.duplicate()
    get_viewport().gui_release_focus()
    _set_value(previous.value)
    if previous.error != null:
        invalid[selected] = previous.error
        dirty[selected] = true
    _select(selected)

func _choice(i: int):
    if not syncing: _set_value(bool(i) if rows[selected].kind == "bool" else i)

func _change_text(raw: String):
    if syncing or selected == "" or not warning.is_empty(): return
    var row: Dictionary = rows[selected]
    var value = raw
    var error := ""
    if row.kind in ["number", "int"]:
        var s := raw.strip_edges()
        if row.kind == "int":
            if not s.is_valid_int(): error = "请输入整数"
            else: value = s.to_int()
        elif not s.is_valid_float() or not is_finite(s.to_float()):
            error = "请输入有效数值"
        else: value = s.to_float()
        if error == "":
            if row.has("min") and value < row.min: error = "最小值为 " + str(row.min)
            if row.has("max") and value > row.max: error = "最大值为 " + str(row.max)
    elif row.kind == "json":
        var parsed := JSON.new()
        if parsed.parse(raw) != OK:
            error = "JSON 第 %d 行格式有误" % (parsed.get_error_line() + 1)
        elif typeof(parsed.data) != typeof(row.value):
            error = "请保留原有的 JSON 结构"
        else: value = parsed.data
    elif row.kind != "text": return
    if error != "":
        invalid[selected] = {"raw":raw, "error":error}
        dirty[selected] = true
        _notice("")
    else: _set_value(value)

func _set_value(value):
    if not warning.is_empty() or rows[selected].kind == "readonly": return
    var base = rows[selected].value
    invalid.erase(selected)
    if _same(value, base): changes.erase(selected)
    else: changes[selected] = value
    if _same(saved.get(selected, base), value): dirty.erase(selected)
    else: dirty[selected] = true
    _notice("")

func _reset_one():
    _set_value(rows[selected].value)
    _find(selected)

func _revert_one():
    _set_value(saved.get(selected, rows[selected].value))
    _find(selected)

func _copy_id():
    DisplayServer.clipboard_set(selected)
    _notice("已复制字段 ID")

func _notice(message: String, error := false):
    status = message
    failure = error
    tooltip_text = message
    _refresh()

func _save() -> bool:
    if not warning.is_empty(): return false
    if not invalid.is_empty():
        locate(invalid.keys()[0])
        _notice("有 %d 项输入有误，请先修正当前字段" % invalid.size(), true)
        _focus_value()
        return false
    if dirty.is_empty(): return true
    var problem: String = adapter.save(changes.duplicate(true))
    if not problem.is_empty():
        for id in dirty:
            if id in problem or (id.begins_with("text/") and problem.ends_with("·  " + str(rows[id].label))):
                locate(id)
                break
        _notice(problem, true)
        return false
    saved = changes.duplicate(true)
    dirty.clear()
    _find(selected)
    _notice("保存成功，重启游戏后生效")
    return true

func _request(action: String):
    if action != "reset" and dirty.is_empty():
        _leave(action)
        return
    prompting = action
    get_viewport().gui_release_focus()
    var reset := action == "reset"
    var exit := action == "quit"
    prompt.text = ("恢复所有分类的默认内容？\n保存前可以逐项撤销，当前未保存的输入将被清除。" if reset else
        "尚有 %d 项修改未保存。\n是否保存后%s？" % [dirty.size(), "退出游戏" if exit else "返回主菜单"])
    buttons.Confirm.text = "全部恢复" if reset else ("保存并退出" if exit else "保存并返回")
    buttons.Discard.visible = not reset
    shield.show()
    buttons.Cancel.grab_focus()

func _cancel():
    prompting = ""
    shield.hide()
    table.grab_focus()

func _discard():
    var action := prompting
    _cancel()
    _leave(action)

func _confirm():
    var action := prompting
    _cancel()
    if action == "reset":
        invalid.clear()
        changes.clear()
        dirty.clear()
        for id in saved: dirty[id] = true
        _find(selected)
        _notice("已恢复默认内容，保存后重启游戏生效" if not dirty.is_empty() else "已恢复默认内容")
    elif _save(): _leave(action)

func _leave(action: String):
    if action == "quit": get_tree().quit()
    elif action == "leave": adapter.leave()

func _input(e: InputEvent):
    if adapter == null or not (e is InputEventKey and e.pressed and not e.echo): return
    if prompting != "":
        if e.keycode == KEY_ESCAPE: _cancel()
        elif e.keycode in [KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
            var chain := [buttons.Cancel, buttons.Confirm]
            if buttons.Discard.visible: chain.insert(1, buttons.Discard)
            var i := chain.find(get_viewport().gui_get_focus_owner())
            var step := -1 if e.shift_pressed or e.keycode in [KEY_LEFT, KEY_UP] else 1
            chain[posmod(i+step, chain.size())].grab_focus()
        elif e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
            var focused := get_viewport().gui_get_focus_owner()
            if focused != null and dialog.is_ancestor_of(focused): return
            buttons.Cancel.grab_focus()
    elif e.keycode == KEY_ESCAPE:
        if editing: _undo_entry()
        elif query.has_focus() or source.has_focus() or original.has_focus() or body.has_focus():
            table.grab_focus()
        else: _request("leave")
    elif e.is_command_or_control_pressed() and e.keycode == KEY_S:
        get_viewport().gui_release_focus()
        _save()
    elif e.is_command_or_control_pressed() and e.keycode == KEY_F:
        query.grab_focus()
        query.select_all()
    else: return
    get_viewport().set_input_as_handled()

func _put(node: Control, x: float, y: float, w: float, h: float):
    node.position = Vector2(x, y).round()
    node.size = Vector2(w, h).round()

func _layout():
    var h := size.y - 158
    left = Rect2(24, 84, clampf(floorf(size.x * .168), 210, 280), h)
    var w := clampf(floorf(size.x * .314), 384, 560)
    right = Rect2(size.x - w - 24, 84, w, h)
    center = Rect2(left.end.x + 14, 84, right.position.x-left.end.x-28, h)
    var split := floorf(h * .49)
    _put(header, 8, 6, size.x-16, 66)
    _put(buttons.Save, size.x - 220, 10, 184, 58)
    _put(buttons.ResetAll, size.x - 386, 18, 150, 42)
    _put(buttons.Back, 24, size.y - 66, 170, 58)
    _put(buttons.Clear, left.end.x-112, left.position.y+9, 100, 33)
    _put(categories, left.position.x+12, left.position.y+52, left.size.x-24, split-62)
    _put(sections, left.position.x+12, left.position.y+split+45, left.size.x-24, h-split-57)
    var x := center.position.x+14
    var y := center.position.y+14
    w = center.size.x-28
    _put(query, x, y, w, 40)
    for i in 3: _put(buttons["Filter"+str(i)], x + i*88, y+50, 82, 34)
    _put(table, x, y+96, w, h-168)
    per_page = clampi(floori(table.size.y/49.), 4, 32)
    if not selected.is_empty(): page = maxi(result.find(selected), 0) / per_page
    _put(buttons.Prev, x, center.end.y-48, 98, 36)
    _put(buttons.Next, x+w-98, center.end.y-48, 98, 36)
    x = right.position.x+18
    y = right.position.y
    w = right.size.x-36
    _put(buttons.Copy, x+w-86, y+13, 86, 30)
    _put(source, x, y+96, w, 86)
    var box_h := clampf(floorf(h*.16), 86, 180)
    _put(original, x, y+224, w, box_h)
    _put(number, x, y+box_h+268, w, 43)
    _put(choice, x, y+box_h+268, w, 43)
    _put(body, x, y+box_h+268, w, h-box_h-384)
    _put(issue, x, right.end.y-108, w, 44)
    _put(buttons.Revert, x, right.end.y-56, (w-12)/2, 40)
    _put(buttons.Reset, x+(w+12)/2, right.end.y-56, (w-12)/2, 40)
    _put(dialog, (size.x-566)/2, (size.y-202)/2, 566, 202)
    _put(prompt, 26, 19, 514, 102)
    _put(buttons.Cancel, 26, 135, 132, 42)
    _put(buttons.Discard, 237, 135, 138, 42)
    _put(buttons.Confirm, 386, 135, 154, 42)
    _refresh()

func _refresh():
    buttons.Prev.disabled = page == 0
    buttons.Next.disabled = (page + 1) * per_page >= result.size()
    buttons.Save.disabled = dirty.is_empty() or not warning.is_empty()
    buttons.ResetAll.disabled = (changes.is_empty() and invalid.is_empty()) or not warning.is_empty()
    for key in keys: keys[key].sync(buttons[key].text, "", key == "Save" and not dirty.is_empty(), true)
    plate.queue_redraw()
    buttons.Clear.disabled = group == "" and section == "" and filter == 0 and query.text == ""
    for i in 3: _style_button(buttons["Filter"+str(i)], i == filter)
    if selected != "":
        var row: Dictionary = rows[selected]
        var locked: bool = not warning.is_empty() or row.kind == "readonly"
        buttons.Revert.disabled = locked or not dirty.has(selected)
        buttons.Reset.disabled = locked or (not changes.has(selected) and not invalid.has(selected))
        var msg := ""
        if invalid.has(selected):
            msg = invalid[selected].error
        elif row.kind in ["int","number"]:
            var limits := PackedStringArray()
            if row.has("min"): limits.append("最小 " + str(row.min))
            if row.has("max"): limits.append("最大 " + str(row.max))
            if row.has("step"): limits.append("步长 " + str(row.step))
            msg = "    /    ".join(limits)
        elif row.kind == "json": msg = "保留数组与对象的原有结构"
        elif row.kind == "text": msg = "请保留原文中的格式占位符和换行"
        issue.text = msg
        issue.add_theme_color_override("font_color", RED if invalid.has(selected) else DIM)
    table.queue_redraw()
    queue_redraw()

func _text(s: String, x: float, y: float, w: float, fs: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, font: Font = face):
    draw_string(font, Vector2(x,y).round(), s, align, w, fs, color)

func _short(s: String, w: float, fs: int) -> String:
    var line := s.left(140).replace("\n", " / ").replace("\t", "  ").strip_edges()
    if face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w: return line
    var lo := 0
    var hi := line.length()
    while lo + 1 < hi:
        var mid := (lo + hi) / 2
        if face.get_string_size(line.left(mid)+"…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w: hi = mid
        else: lo = mid
    return line.left(lo)+"…"

func _draw_table():
    if result.is_empty():
        table.draw_string(face, Vector2(0, table.size.y*.5), ["没有匹配的字段", "未找到覆盖项", "没有待保存的修改"][filter], HORIZONTAL_ALIGNMENT_CENTER, table.size.x, 18, DIM)
        return
    var h := table.size.y / per_page
    var w := table.size.x
    var col := floorf(w * .63)
    for n in per_page:
        var i := page * per_page + n
        if i >= result.size(): break
        var id := result[i]
        var row: Dictionary = rows[id]
        var top := roundf(n*h)
        var y := roundf(top + h*.5)
        var active := selected == id
        var fill := Color("3b3327") if active else (Color("263940") if hover == i else DARK)
        var tint := RED if invalid.has(id) else (GOLD if dirty.has(id) else MINT if changes.has(id) else DIM)
        table.draw_rect(Rect2(0,top,w,roundf((n+1)*h)-top-1), fill)
        if active: table.draw_rect(Rect2(0,top,3,h-1), GOLD)
        if dirty.has(id) or changes.has(id): table.draw_circle(Vector2(w-12, y), 4.5, tint)
        var same_text: bool = row.kind == "text" and row.label == row.value and not changes.has(id)
        var title := _short(row.label, (w if same_text else col)-24, 17)
        var path := _short(row.group+"   /   "+row.section, col-24, 14)
        var preview: String = invalid[id].raw if invalid.has(id) else _format(row,changes.get(id,row.value))
        if row.kind == "readonly": preview = "只读    " + preview
        table.draw_string(face, Vector2(14,y-1), title, HORIZONTAL_ALIGNMENT_LEFT, w-24, 17, GOLD if active else TEXT)
        table.draw_string(face, Vector2(14,y+18), path, HORIZONTAL_ALIGNMENT_LEFT, col-24, 14, DIM)
        if not same_text:
            table.draw_string(face, Vector2(col,y+6), _short(preview,w-col-26,16), HORIZONTAL_ALIGNMENT_RIGHT, w-col-26, 16, tint if dirty.has(id) or changes.has(id) else TEXT)

func _draw():
    if adapter == null or buttons.is_empty(): return
    draw_rect(Rect2(Vector2.ZERO, size), INK)
    # The metal title plate is a separate layer below the interactive keys.
    for area in [left, center, right]:
        draw_rect(area, PANEL)
        draw_rect(Rect2(area.position, Vector2(area.size.x,2)), GOLD if area == right else LINE)
    _text("分类", left.position.x+16, left.position.y+33, 88, 18, TEXT)
    var split := floorf(left.size.y*.49)
    draw_rect(Rect2(left.position.x, left.position.y+split, left.size.x, 1), LINE)
    _text("对象", left.position.x+16, left.position.y+split+30, left.size.x-32, 18, TEXT)
    _text("%d 项" % result.size(), center.position.x+280, center.position.y+87, center.size.x-298, 16, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
    _text("%d   /   %d" % [0 if result.is_empty() else page+1, ceili(float(result.size())/per_page)], center.position.x+118, center.end.y-23, center.size.x-236, 17, TEXT, HORIZONTAL_ALIGNMENT_CENTER, code)
    var x := right.position.x+18
    var y := right.position.y
    var w := right.size.x-36
    if selected.is_empty():
        _text("选择字段后查看详细内容", x, y + right.size.y*.5, w, 17, DIM, HORIZONTAL_ALIGNMENT_CENTER)
    else:
        var row: Dictionary = rows[selected]
        var path: String = row.group + "   /   " + row.section
        _text(_short(path,w-96,15), x, y+34, w-96, 15, GOLD)
        _text(_short(row.label,w,21), x, y+75, w, 21, TEXT)
        _text("默认内容", x, y+211, w, 16, DIM)
        var current: String = "只读" if row.kind == "readonly" or not warning.is_empty() else ("编辑内容   /   " + KIND.get(row.kind,""))
        var state := "输入有误" if invalid.has(selected) else ("未保存" if dirty.has(selected) else "已覆盖" if changes.has(selected) else "默认")
        _text(current, x, body.position.y-13, w, 16, TEXT)
        _text(state, x, body.position.y-13, w, 15, RED if invalid.has(selected) else GOLD if dirty.has(selected) else MINT if changes.has(selected) else DIM, HORIZONTAL_ALIGNMENT_RIGHT)
    var footer := status if not status.is_empty() else "双击字段开始编辑     /     Ctrl+F 搜索     /     Ctrl+S 保存"
    _text(_short(footer,size.x-560,16), 208, size.y-31, size.x-560, 16, RED if failure else TEXT if status != "" else DIM)
    Metal.lamp(self, Vector2(size.x-308,size.y-37), MINT, not changes.is_empty())
    _text("已覆盖  %d" % changes.size(), size.x-294, size.y-31, 125, 16, MINT)
    var c := RED if not invalid.is_empty() else GOLD
    Metal.lamp(self, Vector2(size.x-157,size.y-37), c, not dirty.is_empty())
    _text("未保存  %d" % dirty.size(), size.x-143, size.y-31, 125, 16, c)

func _header():
    var locked := not warning.is_empty()
    var lamp := RED if locked or failure else GOLD if not dirty.is_empty() else Metal.MINT
    Metal.lamp(plate, Vector2(42,34), lamp)
    plate.draw_string(code, Vector2(64,42), "THE THING    /", HORIZONTAL_ALIGNMENT_LEFT, 150, 21, Metal.TEXT)
    plate.draw_string(face, Vector2(210,42), "内容编辑器", HORIZONTAL_ALIGNMENT_LEFT, 160, 22, Metal.TEXT)
    var w := plate.size.x - 764
    plate.draw_style_box(Metal.box(Color("101911"), Metal.EDGE), Rect2(350,13,w,40))
    var text := "只读   /   " + warning if locked else "保存后需重新启动游戏，修改才会生效"
    plate.draw_string(face, Vector2(364,39), _short(text,w-28,16), HORIZONTAL_ALIGNMENT_LEFT, w-28, 16, RED if locked else Metal.MINT)
