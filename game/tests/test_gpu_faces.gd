extends SceneTree
# Run with the compatibility renderer. Headless dummy rendering cannot compare pixels.
class Sheet extends Node2D:
 var renderer=preload("res://atlas_integration/renderer.gd").new()
 var accelerated=false
 var phase=0
 var submitted=0
 func _draw():
  submitted=0
  var zoom=scale.x
  draw_rect(Rect2(0,0,1440/zoom,720/zoom),Color("#150e20"))
  if accelerated:renderer.begin_faces(self)
  var names=renderer.face_sets.cells.poses.keys()
  for i in names.size():
   var emotion=names[i]
   for family in 2:
    var id="virus_basic" if family else "core"
    var spec=renderer.face_set_for(id)
    var f=renderer.face
    f.poses=spec.poses
    f.eye_scale=Vector2(spec.eye_scale[0],spec.eye_scale[1])
    f.show_brows=not family
    f.blink=[0.,0.,0.35,1.,0.0,0.0,0.0][phase]
    f.lens=0.6 if phase==1 else 0.
    f.opacity=0.55 if phase==6 else 1.
    f.show_angry_brows=phase==5 and not family
    var weights={emotion:1.}
    if phase==1:
     weights[emotion]=0.57
     weights[names[(i+1)%names.size()]]=0.43
    if phase==6:
     weights[emotion]=0.5
     weights[names[(i+2)%names.size()]]=0.34
     weights[names[(i+6)%names.size()]]=0.16
    var look=Vector2.RIGHT.rotated(i*0.68+phase)
    for k in 3:
     var width=[116.,24.,10.][k]
     var p=Vector2(80+160*(i%9)+[0,-24,24][k],180*(i/9)+360*family+[66,155,155][k])
     var no_mouth=phase==5
     if accelerated:
      if renderer.current_batch.submit(f,p/zoom,width/zoom,weights,look,1.21,no_mouth,family==1):submitted+=1
     else:
      f.draw(self,p/zoom,width/zoom,weights,look,1.21,no_mouth)
  if accelerated:renderer.end_faces()

func _initialize():call_deferred("run")
func run():
 if DisplayServer.get_name()=="headless":
  print("GPU required")
  quit(2)
  return
 var vp=SubViewport.new()
 vp.size=Vector2i(1440,720)
 vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 root.add_child(vp)
 var sheet=Sheet.new()
 vp.add_child(sheet)
 var failed=false
 for phase in 7:
  sheet.phase=phase
  sheet.scale=Vector2.ONE*(3.0 if phase==4 else (0.5 if phase==5 else 1.0))
  var results=[]
  for use_gpu in [false,true]:
   sheet.accelerated=use_gpu
   sheet.material=null
   if use_gpu:
    sheet.material=ShaderMaterial.new()
    sheet.material.shader=load("res://shaders/stroke_geometry.gdshader")
   sheet.queue_redraw()
   for frame in 3:await RenderingServer.frame_post_draw
   if use_gpu and sheet.submitted!=108:failed=true
   var img=vp.get_texture().get_image()
   results.append(img)
   img.save_png("user://faces-%d-%d.png"%[phase,int(use_gpu)])
  var metrics=results[0].compute_image_metrics(results[1],false)
  print("Phase ",phase," ",metrics," ",OS.get_user_data_dir())
  # Metrics are measured in 8-bit channel values. Also guard each small
  # preview so a missing feature cannot hide in a mostly empty sheet.
  if metrics.root_mean_squared>3.0 or metrics.mean>0.35:failed=true
  for i in 36:
   var rect=Rect2i(160*(i%9)+35,180*(i/9)+137,90,36)
   var small=results[0].get_region(rect).compute_image_metrics(results[1].get_region(rect),false)
   if small.mean>2.0:
    push_error("Small face mismatch %d, phase %d"%[i,phase])
    failed=true
 quit(int(failed))
