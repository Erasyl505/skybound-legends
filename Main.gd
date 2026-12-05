extends Node3D

const MAP_HALF := 22.5 # 4500 Unreal cm = 45 m in Godot
const TREE_DIR := "res://assets/nature/glTF/"
const VILLAGE_DIR := "res://assets/village/glTF/"
const MOB_DIR := "res://assets/bestiary/GLB (Godot-Unreal)/"
var rng := RandomNumberGenerator.new()
var green := StandardMaterial3D.new()
var rock := StandardMaterial3D.new()
var water := StandardMaterial3D.new()
var wood := StandardMaterial3D.new()

func _ready() -> void:
 rng.seed = 20261203
 green.albedo_color = Color(0.20,0.34,0.16)
 rock.albedo_color = Color(0.22,0.25,0.24)
 rock.roughness = 0.95
 water.albedo_color = Color(0.08,0.34,0.48,0.78)
 water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
 wood.albedo_color = Color(0.36,0.22,0.12)
 _environment(); _island(); _lake(); _trails(); _village(); _cave(); _dungeon(); _vegetation(); _points_of_interest(); _lighting(); _camera()

func _mat_box(parent: Node, pos: Vector3, size: Vector3, mat: Material, name := "") -> MeshInstance3D:
 var m := MeshInstance3D.new(); m.name = name
 var b := BoxMesh.new(); b.size = size; m.mesh = b; m.position = pos; m.material_override = mat
 parent.add_child(m); return m

func _environment() -> void:
 var env := WorldEnvironment.new(); var e := Environment.new()
 e.background_mode = Environment.BG_SKY; e.sky = Sky.new(); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
 e.ambient_light_color = Color(0.68,0.77,0.82); e.ambient_light_energy = 0.65
 e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.fog_enabled = true; e.fog_light_color = Color(0.69,0.79,0.77); e.fog_density = 0.006
 env.environment = e; add_child(env)

func _island() -> void:
 var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var steps := 100; var span := 45.0
 for z in range(steps):
  for x in range(steps):
   var a := Vector2(-MAP_HALF + span*x/steps, -MAP_HALF + span*z/steps)
   var b := Vector2(-MAP_HALF + span*(x+1)/steps, -MAP_HALF + span*(z+1)/steps)
   _terrain_tri(st, Vector2(a.x,a.y), Vector2(b.x,a.y)); _terrain_tri(st, Vector2(a.x,b.y), Vector2(b.x,b.y))
 st.generate_normals(); var mi := MeshInstance3D.new(); mi.name="Остров • земля 45×45 м"; mi.mesh=st.commit(); mi.material_override=green; add_child(mi)
 for i in range(5):
  var c := CylinderMesh.new(); c.top_radius = 21.8 - i*2.0; c.bottom_radius = 18.8 - i*2.1; c.height = 1.35
  var layer := MeshInstance3D.new(); layer.mesh=c; layer.material_override=rock; layer.position.y = -0.72 - i*1.02; add_child(layer)

func _terrain_tri(st: SurfaceTool, a: Vector2, b: Vector2) -> void:
 var c := Vector2(b.x,a.y); var d := Vector2(a.x,b.y)
 st.add_vertex(Vector3(a.x,_height(a),a.y)); st.add_vertex(Vector3(d.x,_height(d),d.y)); st.add_vertex(Vector3(c.x,_height(c),c.y))
 st.add_vertex(Vector3(c.x,_height(c),c.y)); st.add_vertex(Vector3(d.x,_height(d),d.y)); st.add_vertex(Vector3(b.x,_height(b),b.y))

func _height(p: Vector2) -> float:
 var edge: float = maxf(absf(p.x),absf(p.y)) / MAP_HALF
 var hills := sin(p.x*0.34)*0.48 + cos(p.y*0.29)*0.38 + sin((p.x+p.y)*0.21)*0.28
 var mountain := 4.2 * exp(-((p.x-12.0)*(p.x-12.0)+(p.y-12.0)*(p.y-12.0))/38.0)
 return -0.25 + hills + mountain - max(0.0,edge-0.72)*14.0

func _lake() -> void:
 var lake := MeshInstance3D.new(); lake.name="Озеро Светляков"; var cyl := CylinderMesh.new(); cyl.top_radius=4.4; cyl.bottom_radius=4.4; cyl.height=0.12; lake.mesh=cyl; lake.material_override=water; lake.position=Vector3(2,0.05,1); add_child(lake)
 for i in range(16):
  var a := TAU*float(i)/16.0; var reed := _asset(TREE_DIR+"Plant_1.gltf",Vector3(2+cos(a)*4.1,0.1,1+sin(a)*4.1),Vector3.ONE*0.28,"Камыш у озера")

func _trails() -> void:
 var pts := [Vector3(-15,0.1,13),Vector3(-9,0.12,10),Vector3(-4,0.12,5),Vector3(0,0.12,2),Vector3(2,0.12,1),Vector3(7,0.3,5),Vector3(11,1.0,10),Vector3(13,2.0,14)]
 for i in range(pts.size()-1):
  var mid: Vector3=(pts[i]+pts[i+1])*0.5; var diff: Vector3=pts[i+1]-pts[i]
  var path := _mat_box(self,mid,Vector3(1.25,0.12,diff.length()),wood,"Тропа"); path.look_at(pts[i+1],Vector3.UP)

func _asset(path: String, pos: Vector3, scl: Vector3, label: String, parent: Node = null) -> Node3D:
 if not ResourceLoader.exists(path): return null
 var resource: Resource = load(path)
 if resource == null or not resource is PackedScene: return null
 var packed := resource as PackedScene
 var n := packed.instantiate(); n.name=label; n.position=pos; n.scale=scl; (parent if parent != null else self).add_child(n); return n

func _village() -> void:
 var center := Vector3(-14,0,13)
 # Небольшая уютная площадь с модульными стенами и крышами из набора деревни.
 for h in range(3):
  var p := center + Vector3(float(h%2)*4.5-2.0,0,float(h/2)*4.2-2.0)
  var base := Node3D.new(); base.name="Дом деревни %d"%h; base.position=p; add_child(base)
  _asset(VILLAGE_DIR+"Wall_Plaster_Door_Round.gltf",Vector3(-1.35,0,0),Vector3.ONE*0.48,"Фасад",base)
  _asset(VILLAGE_DIR+"Wall_Plaster_Straight.gltf",Vector3(1.35,0,0),Vector3(0.48,0.48,0.48),"Стена",base)
  _asset(VILLAGE_DIR+"Wall_Plaster_Straight.gltf",Vector3(0.0,0,-1.35),Vector3(0.48,0.48,0.48),"Стена",base)
  _asset(VILLAGE_DIR+"Roof_RoundTiles_6x6.gltf",Vector3(0,2.35,0),Vector3.ONE*0.48,"Черепичная крыша",base)
 _mat_box(self,Vector3(-14,0.04,8.7),Vector3(4.5,0.1,2.1),wood,"Площадь деревни")
 for i in range(7):
  _asset(VILLAGE_DIR+"Prop_WoodenFence_Single.gltf",Vector3(-18+i*1.0,0,16),Vector3.ONE*0.55,"Ограда деревни")

func _cave() -> void:
 var portal:=StandardMaterial3D.new(); portal.albedo_color=Color(0.018,0.022,0.025); portal.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 _mat_box(self,Vector3(13,2.05,13.72),Vector3(2.45,2.35,0.18),portal,"Тёмный проём пещеры")
 _mat_box(self,Vector3(11.52,2.05,13.72),Vector3(0.58,3.05,0.9),rock,"Скала входа • левая стойка")
 _mat_box(self,Vector3(14.48,2.05,13.72),Vector3(0.58,3.05,0.9),rock,"Скала входа • правая стойка")
 _mat_box(self,Vector3(13,3.55,13.72),Vector3(3.45,0.62,0.9),rock,"Скала входа • перемычка")
 _mat_box(self,Vector3(13,0.55,13.72),Vector3(3.45,0.42,1.15),rock,"Скала входа • ступень")

func _dungeon() -> void:
 var stone:=StandardMaterial3D.new(); stone.albedo_color=Color(0.12,0.14,0.15); stone.roughness=1.0
 # Short walkable tunnel continues from the entrance into the hillside.
 _mat_box(self,Vector3(13,1.9,17.2),Vector3(3.0,0.22,5.2),rock,"Пещера • пол тоннеля")
 _mat_box(self,Vector3(11.6,3.0,17.2),Vector3(0.25,2.2,5.2),rock,"Пещера • левая стена")
 _mat_box(self,Vector3(14.4,3.0,17.2),Vector3(0.25,2.2,5.2),rock,"Пещера • правая стена")
 _mat_box(self,Vector3(13,4.1,17.2),Vector3(3.0,0.25,5.2),rock,"Пещера • свод")
 _mat_box(self,Vector3(13,2.9,19.8),Vector3(3.0,2.0,0.25),stone,"Тёмная глубина данжа")
 var glow:=OmniLight3D.new(); glow.position=Vector3(13,3.4,17.3); glow.light_color=Color(0.95,0.42,0.15); glow.light_energy=1.1; glow.omni_range=5.5; add_child(glow)

func _vegetation() -> void:
 var trees=["CommonTree_1.gltf","CommonTree_2.gltf","CommonTree_3.gltf","Pine_1.gltf","Pine_2.gltf","TwistedTree_1.gltf"]
 for i in range(110):
  var x:=rng.randf_range(-20,20); var z:=rng.randf_range(-20,20)
  if Vector2(x+14,z-12).length()<5.7 or Vector2(x-2,z-1).length()<5.5 or Vector2(x-13,z-14).length()<4.5: continue
  var clear_trail: bool = absf(z-(0.80*x+1.0))<1.4 and x > -15 and x < 14
  if clear_trail: continue
  var f: String = trees[rng.randi_range(0,trees.size()-1)]
  _asset(TREE_DIR+f,Vector3(x,_height(Vector2(x,z))-0.05,z),Vector3.ONE*rng.randf_range(0.65,0.95),"Лесное дерево")
 for i in range(35):
  var x:=rng.randf_range(-20,20); var z:=rng.randf_range(-20,20)
  if Vector2(x-2,z-1).length()<5.0: continue
  _asset(TREE_DIR+"Bush_Common.gltf",Vector3(x,_height(Vector2(x,z)),z),Vector3.ONE*0.38,"Куст")

func _enemy(name: String, pos: Vector3, asset: String, scale_factor := 1.0) -> void:
 var marker := Node3D.new(); marker.name="Точка появления • "+name; marker.position=pos; add_child(marker)
 var ring := MeshInstance3D.new(); var tor := TorusMesh.new(); tor.inner_radius=0.36; tor.outer_radius=0.43; ring.mesh=tor; ring.position.y=0.08
 var mat:=StandardMaterial3D.new(); mat.albedo_color=Color(0.8,0.24,0.12); mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; ring.material_override=mat; marker.add_child(ring)
 if asset!="": _asset(MOB_DIR+asset+".glb",pos+Vector3(0,0.2,0),Vector3.ONE*scale_factor,name)
 else: _placeholder_enemy(name,pos)

func _points_of_interest() -> void:
 # Мягкое кольцо новичка и последующее усложнение по маршруту.
 _enemy("Слизень • поляна новичка",Vector3(-8,0.15,6),"",1)
 _enemy("Слизень • у ручья",Vector3(-2,0.15,-5),"",1)
 _enemy("Гоблин-разведчик",Vector3(6,0.25,7),"Puglin",0.7)
 _enemy("Гоблинский лагерь",Vector3(9,0.35,-6),"Puglin",0.8)
 _enemy("Имп • старая застава",Vector3(15,1,3),"Imp",0.7)
 _enemy("Орк • тренировочная площадка",Vector3(16,0.5,4),"",1.25)
 _enemy("Скелет • вход в пещеру",Vector3(12,2.1,12),"",0.7)
 _enemy("Зомби • глубина пещеры",Vector3(15,2.1,16),"",0.8)
 _enemy("Волк • лесная опушка",Vector3(-5,0.2,-12),"",1)
 _mat_box(self,Vector3(8,0.25,-6),Vector3(4,0.5,3),wood,"Гоблинский костёр — лагерь")
 for j in range(5): _mat_box(self,Vector3(6+j*0.7,0.4,-8),Vector3(0.25,0.8,0.25),rock,"Тотем гоблинов")
 _mat_box(self,Vector3(16,0.35,3),Vector3(3.2,0.35,2.6),wood,"Орочья тренировочная площадка")
 for j in range(3): _mat_box(self,Vector3(15+j*0.9,0.9,1.8),Vector3(0.18,1.1,0.18),rock,"Тренировочный столб")
 # Quest location for the tameable wolf, deliberately calm and away from hostile camps.
 var shrine:=_asset(TREE_DIR+"Rock_Medium_1.gltf",Vector3(-7,0,-13),Vector3.ONE*0.8,"Каменный круг • испытание волка")
 _asset(TREE_DIR+"Mushroom_Common.gltf",Vector3(-6.7,0.2,-13),Vector3.ONE*0.35,"Светящийся гриб")

func _lighting() -> void:
 var sun:=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-48,-32,0); sun.light_color=Color(1.0,0.88,0.68); sun.light_energy=1.25; add_child(sun)

func _camera() -> void:
 var cam:=Camera3D.new(); cam.position=Vector3(30,33,38); cam.current=true; cam.fov=52; add_child(cam); cam.look_at(Vector3(0,0,0),Vector3.UP)


func _placeholder_enemy(title: String, pos: Vector3) -> void:
 var mob:=Node3D.new(); mob.name=title+" • временная модель"; mob.position=pos+Vector3(0,0.15,0); add_child(mob)
 var body_mat:=StandardMaterial3D.new(); body_mat.roughness=0.9
 if title.contains("Скелет"): body_mat.albedo_color=Color(0.78,0.73,0.6)
 elif title.contains("Зомби"): body_mat.albedo_color=Color(0.25,0.42,0.22)
 elif title.contains("Волк"): body_mat.albedo_color=Color(0.34,0.31,0.27)
 else: body_mat.albedo_color=Color(0.35,0.72,0.28)
 if title.contains("Слизень"):
  var slime:=MeshInstance3D.new(); var blob:=SphereMesh.new(); blob.radius=0.42; blob.height=0.58; slime.mesh=blob; slime.scale=Vector3(1.3,0.72,1.1); slime.position.y=0.35; slime.material_override=body_mat; mob.add_child(slime); return
 if title.contains("Волк"):
  var torso:=MeshInstance3D.new(); var cap:=CapsuleMesh.new(); cap.radius=0.28; cap.height=1.15; torso.mesh=cap; torso.rotation.z=PI/2; torso.scale=Vector3(0.75,0.85,0.75); torso.position.y=0.55; torso.material_override=body_mat; mob.add_child(torso)
  _mob_ball(mob,Vector3(0.55,0.62,0),0.24,body_mat,"Голова")
  for x in [-0.35,0.32]:
   for z in [-0.17,0.17]: _mob_bone(mob,Vector3(x,0.38,z),Vector3(x,0.06,z),0.075,body_mat)
  return
 _mob_bone(mob,Vector3(0,0.25,0),Vector3(0,0.92,0),0.2,body_mat)
 _mob_ball(mob,Vector3(0,1.13,0),0.22,body_mat,"Голова")
 if title.contains("Скелет"):
  for z in [-0.13,0.0,0.13]: _mob_bone(mob,Vector3(-0.28,0.77,z),Vector3(0.28,0.77,z),0.045,body_mat)
  _mob_bone(mob,Vector3(-0.38,0.82,0),Vector3(-0.48,0.35,0),0.07,body_mat); _mob_bone(mob,Vector3(0.38,0.82,0),Vector3(0.48,0.35,0),0.07,body_mat)
 else:
  _mob_bone(mob,Vector3(-0.26,0.78,0),Vector3(-0.42,0.34,0),0.1,body_mat); _mob_bone(mob,Vector3(0.26,0.78,0),Vector3(0.42,0.34,0),0.1,body_mat)
  _mob_ball(mob,Vector3(-0.08,1.15,-0.19),0.04,wood,"Глаз"); _mob_ball(mob,Vector3(0.08,1.15,-0.19),0.04,wood,"Глаз")

func _mob_ball(parent: Node, pos: Vector3, radius: float, mat: Material, label: String) -> void:
 var m:=MeshInstance3D.new(); var s:=SphereMesh.new(); s.radius=radius; s.height=radius*2; m.mesh=s; m.position=pos; m.material_override=mat; m.name=label; parent.add_child(m)

func _mob_bone(parent: Node, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
 var m:=MeshInstance3D.new(); var c:=CylinderMesh.new(); c.top_radius=radius*0.75; c.bottom_radius=radius; c.height=a.distance_to(b); m.mesh=c; m.position=(a+b)*0.5; m.quaternion=Quaternion(Vector3.UP,(b-a).normalized()); m.material_override=mat; parent.add_child(m)
