extends RefCounted
# Fictional tuning relative to the current player at 1.0. Never physical ratings.
# load to flatten / intact height limit for rolling onto the body / expected residual height
const TABLE=preload("res://scripts/vehicles.json")
static func vehicle(model:String)->Dictionary:
	return TABLE.data.get(model,{}).get("contact",{})
const LIGHT=["barrier","barricade","crate","cone","case","bicycle"]
const FALL=["lamp","tree","glass","fence"]
static func classify(kind:String,model:String,h:float,load_ratio:float)->Dictionary:
	if kind in LIGHT or kind in FALL:
		return {"mode":"fall" if kind in FALL else "scatter","crush":kind in LIGHT,"climb":false,"block":false}
	var limits=vehicle(model)
	if kind not in ["car","bus"] or limits.is_empty():
		return {"mode":"fixed","crush":false,"climb":false,"block":true}
	var yields=load_ratio>=limits.min_load and kind!="bus" and model!="bus"
	var climb=yields and h>0. and h<=limits.max_height and limits.debris_height<=1.
	return {"mode":"ride" if climb else "stop","crush":yields,"climb":climb,"block":not climb}
