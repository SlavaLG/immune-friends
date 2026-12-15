extends SceneTree
# Run after Godot import and before export. Keep the approved PNGs as masters.
const ROOT="res://assets/atlas_integration/"
const OUT=ROOT+"packed/"
func _initialize():
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
 var entries={}
 var canonical={}
 var files=DirAccess.get_files_at(ROOT)
 for file in files:
  if not file.ends_with(".png") or not "--" in file:continue
  var key=file.get_basename()
  var digest=FileAccess.get_sha256(ROOT+file)
  if not canonical.has(digest):
   var image=load(ROOT+file).get_image()
   if image==null or image.get_size()!=Vector2i(2048,2304):
    push_error("Unsupported sheet "+file)
    quit(1)
    return
   var clip=pack_sheet(image,key)
   if clip.is_empty():
    push_error("Could not verify "+file)
    quit(1)
    return
   canonical[digest]=clip
  entries[key]=canonical[digest]
  if entries.size()%100==0:print("Packed ",entries.size())
 if entries.is_empty():quit(1);return
 var out=FileAccess.open(OUT+"index.json",FileAccess.WRITE)
 out.store_string(JSON.stringify(entries))
 out.close()
 print("Verified ",entries.size()," clips / ",canonical.size()," unique sheets")
 quit()
func pack_sheet(image,key):
 var bounds=Rect2i()
 for i in 72:
  var rect=image.get_region(Rect2i(i%8*256,i/8*256,256,256)).get_used_rect()
  if rect.has_area():bounds=bounds.merge(rect) if bounds.has_area() else rect
 if not bounds.has_area():bounds=Rect2i(127,127,2,2)
 # Only discard entire empty mesh bands. Keep a filtering gutter at every cut.
 var lo=Vector2i.ZERO
 var hi=Vector2i(6,6)
 for axis in 2:
  while lo[axis]<2 and (lo[axis]+1)*256.0/6+3<=bounds.position[axis]:lo[axis]+=1
  while hi[axis]>4 and (hi[axis]-1)*256.0/6-3>=bounds.end[axis]:hi[axis]-=1
 var start=Vector2i.ZERO
 var end=Vector2i(256,256)
 for axis in 2:
  if lo[axis]>0:start[axis]=floori(lo[axis]*256.0/6)-2
  if hi[axis]<6:end[axis]=ceili(hi[axis]*256.0/6)+2
 var size=end-start
 var packed=Image.create_empty(size.x*8,size.y*9,false,image.get_format())
 for i in 72:
  var cell=Vector2i(i%8,i/8)
  packed.blit_rect(image,Rect2i(cell*256+start,size),cell*size)
 var bytes=packed.save_webp_to_buffer(false)
 var check=Image.new()
 if check.load_webp_from_buffer(bytes)!=OK:return {}
 # WebP may discard RGB beneath zero alpha. Preserve the imported edge pixels.
 if check.get_data()!=packed.get_data():
  bytes=packed.save_png_to_buffer()
  if check.load_png_from_buffer(bytes)!=OK or check.get_data()!=packed.get_data():return {}
 var out=FileAccess.open(OUT+key+".bin",FileAccess.WRITE)
 if not out:return {}
 out.store_buffer(bytes)
 out.close()
 return [key,start.x,start.y,size.x,size.y,lo.x,lo.y,hi.x,hi.y,bytes[0]==137]
