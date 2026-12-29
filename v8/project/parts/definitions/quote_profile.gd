class_name ThingQuote
extends Resource
## 成套报价，不按机腿数量拆分。两套主甲与武器使用各自的 cost。
@export_group("基础整机（工业点）")
@export_range(0,100000,1) var frame_and_legs := 2023
@export_range(0,100000,1) var power := 1889
@export_range(0,100000,1) var optics := 405
@export_range(0,100000,1) var assembly := 605

func subtotal() -> int:
    return frame_and_legs + power + optics + assembly
