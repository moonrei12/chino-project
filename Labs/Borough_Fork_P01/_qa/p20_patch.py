from pathlib import Path
import shutil
dest=Path('_qa/p20_backup')
dest.mkdir(exist_ok=True)
def patch(name,pairs):
    file=Path('scripts')/(name+'.gd')
    src=file.read_text(encoding='utf8')
    for a,b in pairs:
        assert src.count(a)==1,(name,a)
        src=src.replace(a,b)
    assert not (dest/file.name).exists()
    shutil.copyfile(file,dest/file.name)
    file.write_bytes(src.encode())
patch('fork',[('var street_daylight=', 'var terrace_shadows=preload("res://scripts/terrace_shadows.gd").new()\nvar street_daylight='),('street_daylight.build(self)','street_daylight.build(self)\n\tterrace_shadows.collect(self)'),('func _set_night(value:bool):','func _process(dt:float)->void:\n\tsuper._process(dt)\n\tterrace_shadows.update(self)\n\nfunc _set_night(value:bool):\n\tterrace_shadows.refresh_probes()')])
patch('row_frontage',[('func sync_damage():','var lit_mask=-1\nvar lit_upper=-1\n\nfunc sync_damage():'),('''	for lamp in room_lights:
		lamp.visible=(upper_broken&int(lamp.get_meta("window_bits")))==0
	if flame:flame.visible=(mask&blaze)==0
	for lamp in lights:
		var idx=int((lamp.position.x/frontage_width+.5)*modules*5.)
		lamp.visible=(mask&(1<<(idx+1)))==0
		if lamp==hot and blaze:lamp.visible=(mask&blaze)==0''','''	if lit_upper!=upper_broken:
		lit_upper=upper_broken
		for lamp in room_lights:
			lamp.visible=(upper_broken&int(lamp.get_meta("window_bits")))==0
	if lit_mask==mask:return
	lit_mask=mask
	if flame:
		flame.visible=(mask&blaze)==0
		set_process(flame.visible)
	for lamp in lights:
		var idx=int((lamp.position.x/frontage_width+.5)*modules*5.)
		var bits=blaze if lamp==hot and blaze!=0 else (1<<(idx+1))
		lamp.visible=(mask&bits)==0'''),('	mask|=1<<int(bay.slot)\n	sync_damage()', '''	var bit=1<<int(bay.slot)
	if (mask&bit)==0:
		mask|=bit
		sync_damage()''')])
apex=Path('scripts/borough_apex.gd').read_text()
a=apex.index('	for kind in intact_nodes.keys():promote_finish(kind)')
b=apex.index('	if bay.art==null:',a)
patch('borough_apex',[(apex[a:b],'	if (mask&(1<<slot))==0:\n'+''.join('	'+line for line in apex[a:b].splitlines(True)))])
