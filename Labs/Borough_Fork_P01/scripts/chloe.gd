extends RefCounted
# Session state belongs to the crew member, independent of boarding and weapon selection.
const NAME="클로이 베넷"
const STATS={"사격":45,"운전":35,"정비":35,"수색":45,"의료":25,"근력":40,"화술":65,"사기":65}
const CAPACITY=[13,30]
const MAG_COUNT=[2,3]
const MAX_HP=100
var hp=MAX_HP
var cooldown=0.
var mags=[[],[]]
var reload_left=0.
var next_slot=-1
var reloading=-1
var show_card=false

func _init():
	for k in 2:
		mags[k].resize(MAG_COUNT[k])
		mags[k].fill(CAPACITY[k])

func reserve(k:int)->int:
	var rounds=0
	for i in range(1,mags[k].size()):rounds+=mags[k][i]
	return rounds

func begin(k:int,seconds:float)->bool:
	if hp<=0 or reloading>=0:return false
	var best=0
	for i in range(1,mags[k].size()):
		if mags[k][i]>mags[k][best]:best=i
	if best==0:return false
	next_slot=best
	reloading=k
	reload_left=seconds
	return true

func cancel():
	next_slot=-1
	reloading=-1
	reload_left=0.

func step(dt:float):
	cooldown=maxf(0.,cooldown-dt)
	if reloading<0:return
	reload_left-=dt
	if reload_left>0.:return
	var stack=mags[reloading]
	var old=stack[0]
	stack[0]=stack[next_slot]
	stack[next_slot]=old
	cancel()

func available(k:int)->bool:
	return hp>0 and reloading<0 and mags[k][0]>0

func status(k:int)->String:
	var label="%02d / %02d"%[mags[k][0],reserve(k)]
	if reloading>=0:return label+"    RELOAD  %.1fs"%reload_left
	if mags[k][0]==0:return label+("    R  RELOAD" if reserve(k)>0 else "    EMPTY")
	return label

func total()->int:
	var value=0
	for stat in STATS.values():value+=stat
	return value
