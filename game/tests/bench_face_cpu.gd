extends SceneTree
class CanvasStub extends RefCounted:
 func draw_polyline(_a,_b,_c,_d):pass
 func draw_colored_polygon(_a,_b):pass
 func get_viewport():return self
 func get_final_transform():return Transform2D.IDENTITY
 func get_global_transform_with_canvas():return Transform2D.IDENTITY
func _initialize():
 var face=load('res://atlas_integration/face.gd').new()
 var libraries=[]
 for kind in ['cells','viruses']:libraries.append(JSON.parse_string(FileAccess.get_file_as_string('res://assets/atlas_integration/faces-'+kind+'.json')).poses)
 var canvas=CanvasStub.new();var samples=[]
 for frame in 100:
  var start=Time.get_ticks_usec()
  for actor in 124:
   face.poses=libraries[actor%2]
   var weights={'calm':0.4,'angry':0.4,'hurt':0.2}
   face.draw(canvas,Vector2.ZERO,32 if actor%2 else 120,weights,Vector2.from_angle(frame*0.1+actor),frame/60.0)
  if frame>=10:samples.append(Time.get_ticks_usec()-start)
 samples.sort();var total=0.0
 for cost in samples:total+=cost
 print('FACE_CPU_124 mean_ms=',total/samples.size()/1000,' p95_ms=',samples[int(samples.size()*0.95)]/1000.0,' (geometry and clipping, excludes GPU)')
 quit()
