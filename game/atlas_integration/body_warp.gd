extends RefCounted
# Presentation-only texture mesh. The hit direction is in local body coordinates.
# A single draw call replaces the sprite only while a directional impact is active.
var meshes=[]
var cursor=0
var draw_frame=-1
func draw(canvas, texture, extent, frame, direction, age, alpha, info=null):
 if draw_frame!=Engine.get_process_frames():
  draw_frame=Engine.get_process_frames();cursor=0
 var vertices=PackedVector2Array()
 var uv=PackedVector2Array()
 var indices=PackedInt32Array()
 var colors=PackedColorArray()
 var n=6
 var lo=Vector2i(info[5],info[6]) if info else Vector2i.ZERO
 var hi=Vector2i(info[7],info[8]) if info else Vector2i(n,n)
 var offset=Vector2(info[1],info[2]) if info else Vector2.ZERO
 var tile=Vector2(info[3],info[4]) if info else Vector2(256,256)
 var impulse=exp(-age*7.0)*cos(age*22.0)
 for y in range(lo.y,hi.y+1):
  for x in range(lo.x,hi.x+1):
   var unit=Vector2(x/float(n),y/float(n))
   var p=(unit-Vector2.ONE*0.5)*extent
   var along=p.dot(direction)/extent
   var across=p.dot(direction.orthogonal())/extent
   var falloff=exp(-pow((along-0.30)/0.22,2)-pow(across/0.28,2))
   p-=direction*extent*0.065*falloff*impulse
   vertices.append(p)
   uv.append((Vector2(frame%8,int(frame/8))+(unit*256-offset)/tile)/Vector2(8,9))
   colors.append(Color(1,1,1,alpha))
 var stride=hi.x-lo.x+1
 for y in hi.y-lo.y:
  for x in hi.x-lo.x:
   var i=y*stride+x
   indices.append_array(PackedInt32Array([i,i+1,i+stride+1,i,i+stride+1,i+stride]))
 var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=uv
 arrays[Mesh.ARRAY_INDEX]=indices;arrays[Mesh.ARRAY_COLOR]=colors
 if cursor==meshes.size():meshes.append(ArrayMesh.new())
 var mesh=meshes[cursor];cursor+=1
 mesh.clear_surfaces();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 canvas.draw_mesh(mesh,texture)
