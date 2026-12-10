extends Node
# dev: dump every dialog line (story, ch2/3, ch4, mission ends) to /tmp/lines.json for voice generation
func _ready():
	var M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	var out:=[]
	for L in [M.missions.story_list(),M.missions.ch2_list(),M.missions.ch4_list()]:
		for d in L:
			for k in ["lines","e"]:
				if d.has(k): out.append_array(d[k])
			if d.has("make"):
				var pr:Dictionary=(d.make as Callable).call()
				if pr.has("end"): out.append_array(pr.end)
	var f:=FileAccess.open("/tmp/lines.json",FileAccess.WRITE);f.store_string(JSON.stringify(out));f.close()
	print("LINES ",out.size())
	get_tree().quit()
