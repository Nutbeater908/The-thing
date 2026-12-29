# 机械计数器 · 铝框转鼓

编号 counter-0　版本 1.0.0

入口文件为 `counter.tscn`。

- 将版本目录整包复制进 Godot 4，实例化 counter.tscn。
- 调用 set_number(638, true) 更新五位读数，可传 false 直接跳字。
- 跳字时可播放 counter.wav。settled(amount) 信号通知跳字完成。

音效按触发顺序列出。

- `counter.wav`
