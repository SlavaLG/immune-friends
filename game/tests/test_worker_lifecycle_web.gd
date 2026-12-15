extends Node
const Main=preload("res://main.tscn")
const Replay=preload("res://scripts/battle_replay.gd")
var checks=0
func check(ok,what):
 if not ok:push_error("LIFECYCLE FAIL: "+what);return false
 checks+=1;print("LIFECYCLE PASS: "+what);return true
func _ready():
 var g=Main.instantiate();g.settings_path="user://lifecycle_settings.cfg";g.save_path="user://lifecycle_save.json";add_child(g)
 await get_tree().process_frame
 g.main_menu.hide();g.modal.hide();g.entering_game=false;g.launch_remaining=0;g.gym_mode=true;g.sim.gym_mode=true;g.sim.cells.clear();g.sim.viruses.clear();g.sim.wave.clear();g.sim.spawn_queue.clear();g.sim.rebuild_links()
 var c=g.sim.make_cell("wall",Vector2(250,0));g.sim.cells.append(c);g.gym_run();g.set_playback_speed(5)
 await get_tree().create_timer(2.0).timeout
 var started=g.sim.elapsed;check(started>1.0 and g.battle_worker!=null,"worker advances Gym at ×5")
 g.paused=true;await get_tree().create_timer(0.5).timeout
 var frozen=g.sim.elapsed;var old_id=g.sim.next_id;await get_tree().create_timer(0.7).timeout
 check(g.battle_worker==null and is_equal_approx(frozen,g.sim.elapsed),"pause stops worker and restores state")
 var extra=g.sim.make_cell("wall",Vector2(-300,-200));g.sim.cells.append(extra);g.sim.money+=10;var money=g.sim.money;var added_id=extra.id
 g.paused=false;await get_tree().create_timer(0.7).timeout
 g.paused=true;await get_tree().create_timer(0.5).timeout
 check(g.sim.elapsed>frozen and not g.sim.cell_by_id(added_id).is_empty() and g.sim.money==money and g.sim.next_id==old_id+1,"paused edits persist across resume and second pause")
 var prior=g.sim.elapsed;g.sim.update(1.0/60);check(is_equal_approx(g.sim.elapsed,prior+1.0/60),"single debug step runs while stopped")
 g.gym_mode=false;g.sim.gym_mode=false;g.sim.reset(913,12);g.sim.cells.clear();g.sim.cells.append(g.sim.make_cell("turret",Vector2(180,0)));g.sim.rebuild_links();g.battle_replay.start(g.sim);g.sim.begin_battle();g.paused=false;g.set_playback_speed(5);g.clock_phase="shop";g.last_phase="battle"
 var remaining=25.0
 while g.sim.phase=="battle" and remaining>0:
  await get_tree().create_timer(0.25).timeout;remaining-=0.25
 check(g.sim.phase=="recap" and g.battle_worker==null,"ordinary battle reaches recap and restores state")
 var replay=g.battle_replay.last;check(not replay.is_empty() and int(replay.get("ticks",0))>0,"replay records exact completed battle")
 if not replay.is_empty():
  var opened=Replay.open(replay)
  if check(not opened.has("error"),"recorded replay opens"):
   var s=opened.sim
   for i in range(int(replay.ticks)):s.update(1.0/60)
   check(Replay.outcome(s)==replay.outcome,"replay reproduces recorded battle outcome")
 await compare_heavy()
 print("LIFECYCLE COMPLETE checks=",checks)
 g.queue_free()
 await get_tree().process_frame
 var label=Label.new()
 add_child(label)
 label.position=Vector2(80,100)
 label.add_theme_font_size_override("font_size",32)
 label.text="Worker lifecycle %d / 9"%checks


# Both solvers receive the same heavy opening. No test-only refills after setup.
func compare_heavy():
 var fixture=preload("res://tests/fixtures/heavy_battle.gd").new()
 fixture.setup()
 var snapshot=preload("res://scripts/workers/snapshot.gd")
 var baseline=preload("res://scripts/simulation.gd").new()
 snapshot.restore(baseline,snapshot.snapshot(fixture))
 var seq=baseline.event_sequence
 var worker=preload("res://scripts/workers/battle_worker.gd").new()
 worker.set_playback_speed(5)
 if worker.start(baseline)!=OK:
  push_error("Could not start heavy comparison")
  return
 worker.add_time(3.0)
 for tick in 180:
  baseline.update(1.0/60)
  if tick%30==29:await get_tree().process_frame
 var deadline=Time.get_ticks_msec()+20000
 while worker.debt()>0.000001 and Time.get_ticks_msec()<deadline:
  await get_tree().process_frame
 worker.stop()
 worker.finish()
 var actual=worker.read()
 var expected=snapshot.snapshot(baseline)
 var differences=[]
 for key in ["cells","viruses","blood","blood_velocity","links","particles","effects","round_losses","elapsed","event_sequence"]:
  if var_to_bytes(expected.fields[key])!=var_to_bytes(actual.final.fields[key]):differences.append(key)
 if actual.final.rng_state!=expected.rng_state:differences.append("rng")
 if var_to_bytes(actual.events)!=var_to_bytes(baseline.events_since(seq)):differences.append("events")
 if actual.final.ticks!=180:differences.append("ticks")
 check(differences.is_empty(),"180 heavy ticks, %d ordered events, mismatches %s"%[actual.events.size(),str(differences)])
