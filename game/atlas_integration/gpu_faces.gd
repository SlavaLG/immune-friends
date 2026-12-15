extends RefCounted
# Per-view float textures. One immutable contour library and one row per draw.
const COLUMNS=14 # 5 state records + 9 pairs of (pose index, blend weight)
const MAX_ROWS=2048
var names=[{},{}]
var library:ImageTexture
var buffer:Image
var params:ImageTexture
var cursor=0
var target:CanvasItem
var white=PackedColorArray([Color.WHITE])
var corners=PackedVector2Array([Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)])

func setup(sets):
 var image=Image.create_empty(216,36,false,Image.FORMAT_RGF)
 var row=0
 for family in 2:
  var poses=sets.viruses.poses if family else sets.cells.poses
  for key in poses:
   names[family][key]=row
   var pose=poses[key]
   var x=0
   for path in [pose.eyes[0],pose.eyes[1],pose.brows[0],pose.brows[1],pose.mouth]:
    for v in path:
     image.set_pixel(x,row,Color(v[0],v[1],0))
     x+=1
   assert(x==216)
   row+=1
 library=ImageTexture.create_from_image(image)

func resize(rows):
 var next=Image.create_empty(COLUMNS,rows,false,Image.FORMAT_RGBAF)
 if buffer:next.blit_rect(buffer,Rect2i(Vector2i.ZERO,buffer.get_size()),Vector2i.ZERO)
 buffer=next
 params=ImageTexture.create_from_image(buffer)

func begin(canvas):
 target=canvas
 cursor=0

func finish():
 if cursor:
  params.update(buffer)
  target.material.set_shader_parameter("face_curves",library)
  target.material.set_shader_parameter("face_rows",params)
 target=null

func submit(rig,position,width,weights,look,time,no_mouth,virus):
 if cursor>=MAX_ROWS or width<=0:return false
 if cursor>=buffer.get_height():resize(buffer.get_height()*2)
 var indices=names[int(virus)]
 var count=0
 var pair=Color(0,0,0,0)
 for key in weights:
  var w=float(weights[key])
  if w<0.0001 or not indices.has(key):continue
  if count%2==0:
   pair=Color(indices[key],w,0,0)
  else:
   pair.b=indices[key];pair.a=w
   buffer.set_pixel(5+count/2,cursor,pair)
  count+=1
 if count==0:return false
 if count%2:buffer.set_pixel(5+count/2,cursor,pair)
 var angry=float(weights.get("angry",0))
 buffer.set_pixel(0,cursor,Color(width,rig.opacity,rig.blink,count))
 buffer.set_pixel(1,cursor,Color(look.x,look.y,rig.lens,rig.lens_scale))
 buffer.set_pixel(2,cursor,Color(angry,weights.get("spiral",0),weights.get("hurt",0),weights.get("cry",0)))
 var brow=(1.0 if rig.show_angry_brows else 1.0-angry) if rig.show_brows else 0.0
 buffer.set_pixel(3,cursor,Color(time,brow,weights.get("blush",0)+weights.get("kiss",0),float(no_mouth)))
 buffer.set_pixel(4,cursor,Color(rig.eye_scale.x,rig.eye_scale.y,0,0))
 # Preserve interleaving with bodies, links and hit effects. Negative UVs tag
 # this quad for the arena shader, leaving sprites and cached arcs untouched.
 var points=PackedVector2Array()
 var uv=PackedVector2Array()
 var extent=Vector2(0.49,0.65)+Vector2.ONE*2.0/width
 for corner in corners:
  var p=corner*extent
  points.append(position+p*width)
  uv.append(Vector2(-100.0-4.0*cursor+corner.x,corner.y))
 target.draw_primitive(points,white,uv)
 cursor+=1
 return true
