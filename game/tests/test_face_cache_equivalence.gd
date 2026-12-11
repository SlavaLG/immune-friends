extends SceneTree
# Golden draw-command hash captured from source 83f6389, Godot 4.7.2.
# Geometry, clipping, strokes and antialias edges must remain bit-identical.
class RecordingCanvas extends RefCounted:
 var hash=HashingContext.new()
 func _init():hash.start(HashingContext.HASH_SHA256)
 func draw_polyline(a,b,c,d):hash.update(var_to_bytes([a,b,c,d]))
 func draw_colored_polygon(a,b):hash.update(var_to_bytes([a,b]))
 func get_viewport():return self
 func get_final_transform():return Transform2D(0.0,Vector2(1.5,1.5),0.0,Vector2.ZERO)
 func get_global_transform_with_canvas():return Transform2D.IDENTITY
func _initialize():
 var face=load('res://atlas_integration/face.gd').new()
 var canvas=RecordingCanvas.new()
 for kind in ['cells','viruses']:
  var library=JSON.parse_string(FileAccess.get_file_as_string('res://assets/atlas_integration/faces-'+kind+'.json'))
  var poses=library.poses
  face.eye_scale=Vector2(library.eye_scale[0],library.eye_scale[1])
  face.poses=poses
  for emotion in poses:
   for width in [24,32,120]:
    for blend in [0.0,0.25,0.5,0.75,1.0]:
     var weights={emotion:blend}
     weights.calm=float(weights.get('calm',0))+(1-blend)
     for look in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
      face.blink=0.3 if width==32 else 0.0
      face.lens=0.5 if width==120 else 0.0
      face.show_brows=kind=='cells'
      face.draw(canvas,Vector2(13,17),width,weights,look,1.25,emotion=='kiss')
 var actual=canvas.hash.finish().hex_encode()
 print('FACE_DRAW_DIGEST ',actual)
 var expected=FileAccess.get_file_as_string('res://tests/fixtures/face_draw_digest.txt').strip_edges()
 if actual!=expected:push_error('Face draw commands changed');quit(1);return
 print('PASS: identical draw commands for both face sets, every emotion, 5 blends, 3 sizes, 4 gaze directions, blink and lens')
 quit()
