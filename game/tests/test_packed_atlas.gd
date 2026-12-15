extends SceneTree
# Run after pack_sheets.gd. Compare the exported data with imported art.
func _initialize():
 var r=preload("res://atlas_integration/renderer.gd").new()
 if r.sheets.is_empty():
  push_error("Pack the atlas before running this check")
  quit(1)
  return
 var groups={}
 for key in r.sheets:
  var canonical=r.sheets[key][0]
  if not groups.has(canonical):groups[canonical]=[]
  groups[canonical].append(key)
 for key in groups:
  if not verify(r,key,groups[key]):
   push_error("Atlas mismatch "+key)
   quit(1)
   return
 for id in r.data.characters:
  var spec=r.data.characters[id]
  var state=r.create(id)
  for i in 12:
   state.body_angle=i*PI/6
   state.preparing=i%2==0
   state.clock=i*0.23
   var width=24.0+i*6
   var expected=0.0
   for p in spec.body_bounds:
    expected=maxf(expected,(Vector2(p[0],p[1])*width*r.resting_scale(state)/spec.width).rotated(state.body_angle).y)
   if expected!=r.bottom_extent(state,width):
    push_error("HP mismatch "+id)
    quit(1)
    return
 print("PASS packed clips=",r.sheets.size()," unique=",groups.size()," HP cases=",r.data.characters.size()*12)
 quit()
func verify(r,key,aliases):
 var info=r.sheets[key]
 var offset=Vector2i(info[1],info[2])
 var size=Vector2i(info[3],info[4])
 var img=Image.new()
 var bytes=FileAccess.get_file_as_bytes(r.PACKED+key+".bin")
 var err=img.load_png_from_buffer(bytes) if info[9] else img.load_webp_from_buffer(bytes)
 if err!=OK or img.get_size()!=size*Vector2i(8,9):return false
 var master=load(r.ROOT+key+".png").get_image()
 for i in 72:
  var pos=Vector2i(i%8,i/8)
  var frame=master.get_region(Rect2i(pos*256,Vector2i(256,256)))
  var used=frame.get_used_rect()
  if used.has_area() and not Rect2i(offset,size).encloses(used):return false
  if frame.get_region(Rect2i(offset,size)).get_data()!=img.get_region(Rect2i(pos*size,size)).get_data():return false
 var digest=FileAccess.get_sha256(r.ROOT+key+".png")
 var misses=r.cache_misses
 for alias in aliases:
  if r.sheets[alias]!=info or FileAccess.get_sha256(r.ROOT+alias+".png")!=digest:return false
  var parts=alias.split("--")
  if not r.texture_for(parts[0],parts[1]) or r.resident_bytes>r.CACHE_BYTES:return false
 return r.cache_misses==misses+1
