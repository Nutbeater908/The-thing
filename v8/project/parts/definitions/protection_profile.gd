class_name ThingProtection
extends Resource
@export_group("共用防护厚度（毫米）")
## 上斜面
@export_range(0,500,.1,"suffix:mm") var main := 45.0
## 顶底板
@export_range(0,500,.1,"suffix:mm") var deck := 20.0
## 髋部
@export_range(0,500,.1,"suffix:mm") var hip := 24.0
## 腿部
@export_range(0,500,.1,"suffix:mm") var leg := 20.0
## 机炮
@export_range(0,500,.1,"suffix:mm") var gun := 12.0
## 弹链
@export_range(0,500,.1,"suffix:mm") var feed := 6.0
## 基础结构
@export_range(0,500,.1,"suffix:mm") var base := 45.0
## 右隔板
@export_range(0,500,.1,"suffix:mm") var linr := 6.0
## 左隔板
@export_range(0,500,.1,"suffix:mm") var linl := 6.0
## 防火隔板
@export_range(0,500,.1,"suffix:mm") var bulk := 10.0

func thickness(armor) -> Dictionary:
    return {"front":armor.front,"side":armor.side,"rear":armor.rear,
        "main":main,"deck":deck,"hip":hip,"leg":leg,"gun":gun,"feed":feed,
        "base":base,"LINR":linr,"LINL":linl,"BULK":bulk}
