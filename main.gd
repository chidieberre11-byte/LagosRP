
extends Node3D
# Lagos RP - Godot 4, everything built in code so project is small and phone-friendly
var player: Node3D
var cam: Camera3D
var cam_yaw := 0.0
var cam_pitch := 0.35
var joy_vec := Vector2.ZERO
var joy_touch := -1
var cam_touch := -1
var last_cam_pos := Vector2.ZERO
var arm_l: MeshInstance3D; var arm_r: MeshInstance3D
var leg_l: MeshInstance3D; var leg_r: MeshInstance3D
var walk_t := 0.0
var gps_label: Label
var joy_base: ColorRect; var joy_knob: ColorRect

func mat(c: Color, rough:=0.8, metal:=0.0) -> StandardMaterial3D:
    var m:=StandardMaterial3D.new(); m.albedo_color=c; m.roughness=rough; m.metallic=metal; return m

func box(parent:Node,pos:Vector3,size:Vector3,material:Material,name:="Box") -> MeshInstance3D:
    var mi:=MeshInstance3D.new(); mi.name=name
    var bm:=BoxMesh.new(); bm.size=size; bm.material=material; mi.mesh=bm
    mi.position=pos; parent.add_child(mi); return mi

func building_texture(base:Color) -> ImageTexture:
    var img:=Image.create(256,256,false,Image.FORMAT_RGB8); img.fill(base)
    for y in range(12):
        for x in range(8):
            var lit = (x*7+y*13)%5==0
            var col = Color(0.95,0.85,0.55) if lit else Color(0.12,0.22,0.35)
            img.fill_rect(Rect2i(12+x*30,12+y*20,18,12),col)
    return ImageTexture.create_from_image(img)

func _ready():
    # Sun + sky
    var sun:=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-50,-35,0)
    sun.shadow_enabled=true; sun.light_energy=1.2; add_child(sun)
    var we:=WorldEnvironment.new(); var env:=Environment.new()
    env.background_mode=Environment.BG_SKY
    var sky:=Sky.new(); var sm:=ProceduralSkyMaterial.new()
    sm.sky_top_color=Color(0.2,0.45,0.85); sm.sky_horizon_color=Color(0.75,0.85,0.95)
    sm.ground_bottom_color=Color(0.3,0.3,0.3); sky.sky_material=sm; env.sky=sky
    env.ambient_light_energy=0.7; env.fog_enabled=true; env.fog_light_color=Color(0.75,0.85,0.95)
    env.fog_density=0.004; we.environment=env; add_child(we)
    # Road, sidewalks, grass
    box(self,Vector3(0,-0.05,0),Vector3(14,0.1,220),mat(Color(0.16,0.16,0.17),0.95),"Road")
    box(self,Vector3(-9,-0.02,0),Vector3(4,0.16,220),mat(Color(0.62,0.62,0.6)),"SidewalkL")
    box(self,Vector3(9,-0.02,0),Vector3(4,0.16,220),mat(Color(0.62,0.62,0.6)),"SidewalkR")
    box(self,Vector3(-25,-0.08,0),Vector3(28,0.1,220),mat(Color(0.25,0.5,0.22)),"GrassL")
    box(self,Vector3(25,-0.08,0),Vector3(28,0.1,220),mat(Color(0.25,0.5,0.22)),"GrassR")
    for i in range(-50,51):
        box(self,Vector3(-0.35,0.01,i*4),Vector3(0.18,0.02,2),mat(Color(0.95,0.75,0.1)))
        box(self,Vector3(0.35,0.01,i*4),Vector3(0.18,0.02,2),mat(Color(0.95,0.75,0.1)))
    # Buildings with window textures
    var cols=[Color(0.75,0.72,0.68),Color(0.65,0.6,0.55),Color(0.8,0.75,0.65),Color(0.55,0.6,0.68)]
    for i in range(14):
        for side in [-1,1]:
            var h=12.0+float((i*37)%18)
            var m:=StandardMaterial3D.new(); m.albedo_texture=building_texture(cols[i%4]); m.roughness=0.85
            box(self,Vector3(side*20,h/2,-90+i*14),Vector3(14,h,11),m,"Building")
    # Trees + street lights + fence
    for i in range(16):
        for side in [-1,1]:
            var z=-90+i*12
            box(self,Vector3(side*11,1.2,z),Vector3(0.35,2.4,0.35),mat(Color(0.35,0.22,0.12)))
            var s:=MeshInstance3D.new(); var sm2:=SphereMesh.new(); sm2.radius=1.6; sm2.height=3.2
            sm2.material=mat(Color(0.16,0.42,0.16)); s.mesh=sm2; s.position=Vector3(side*11,3.6,z); add_child(s)
    # Cars (parked) - metallic paint, glass, wheels
    make_car(Vector3(4,0,-12),Color(0.9,0.9,0.92),false)
    make_car(Vector3(-4,0,18),Color(0.95,0.75,0.05),false)
    make_car(Vector3(4,0,35),Color(0.05,0.05,0.08),true)
    # Player like screenshot: white oversized shirt, black shorts, white shoes
    player=Node3D.new(); player.position=Vector3(0,0,0); add_child(player)
    box(player,Vector3(0,1.25,0),Vector3(0.72,0.85,0.42),mat(Color(0.96,0.96,0.96),0.9),"Shirt")
    box(player,Vector3(0,0.72,0),Vector3(0.6,0.45,0.4),mat(Color(0.05,0.05,0.06)),"Shorts")
    var head:=MeshInstance3D.new(); var hm:=SphereMesh.new(); hm.radius=0.24; hm.height=0.48
    hm.material=mat(Color(0.38,0.24,0.16),0.7); head.mesh=hm; head.position=Vector3(0,1.95,0); player.add_child(head)
    box(player,Vector3(0,2.14,0),Vector3(0.5,0.12,0.5),mat(Color(0.05,0.05,0.05)),"Cap")
    arm_l=box(player,Vector3(-0.48,1.25,0),Vector3(0.2,0.75,0.2),mat(Color(0.38,0.24,0.16)))
    arm_r=box(player,Vector3(0.48,1.25,0),Vector3(0.2,0.75,0.2),mat(Color(0.38,0.24,0.16)))
    leg_l=box(player,Vector3(-0.18,0.32,0),Vector3(0.22,0.65,0.22),mat(Color(0.38,0.24,0.16)))
    leg_r=box(player,Vector3(0.18,0.32,0),Vector3(0.22,0.65,0.22),mat(Color(0.38,0.24,0.16)))
    box(player,Vector3(-0.18,0.06,0.08),Vector3(0.26,0.12,0.42),mat(Color(1,1,1)))
    box(player,Vector3(0.18,0.06,0.08),Vector3(0.26,0.12,0.42),mat(Color(1,1,1)))
    cam=Camera3D.new(); add_child(cam)
    make_hud()

func make_car(pos:Vector3,color:Color,police:bool):
    var car:=Node3D.new(); car.position=pos; add_child(car)
    box(car,Vector3(0,0.55,0),Vector3(1.9,0.65,4.4),mat(color,0.25,0.7),"Body")
    box(car,Vector3(0,1.05,-0.2),Vector3(1.7,0.6,2.2),mat(Color(0.08,0.12,0.18),0.1,0.4),"Glass")
    for x in [-0.85,0.85]:
        for z in [-1.45,1.45]:
            var w:=MeshInstance3D.new(); var cm:=CylinderMesh.new(); cm.top_radius=0.36; cm.bottom_radius=0.36; cm.height=0.28
            cm.material=mat(Color(0.03,0.03,0.03)); w.mesh=cm; w.rotation_degrees=Vector3(0,0,90); w.position=Vector3(x,0.36,z); car.add_child(w)
    if police:
        box(car,Vector3(-0.4,1.45,-0.2),Vector3(0.7,0.18,0.4),mat(Color(0.9,0.1,0.1)))
        box(car,Vector3(0.4,1.45,-0.2),Vector3(0.7,0.18,0.4),mat(Color(0.1,0.2,0.95)))

func make_hud():
    var layer:=CanvasLayer.new(); add_child(layer)
    var money:=Label.new(); money.text="₦ 5,500    FISTS"; money.position=Vector2(980,18)
    money.add_theme_font_size_override("font_size",30); money.add_theme_color_override("font_color",Color(0.3,1,0.5)); layer.add_child(money)
    gps_label=Label.new(); gps_label.text="Turn right in 40 m"; gps_label.position=Vector2(500,18)
    gps_label.add_theme_font_size_override("font_size",26); layer.add_child(gps_label)
    var quest:=Label.new(); quest.text="1/5 Your first day - Get a job"; quest.position=Vector2(940,70)
    quest.add_theme_font_size_override("font_size",20); layer.add_child(quest)
    var map:=ColorRect.new(); map.color=Color(0,0,0,0.45); map.position=Vector2(16,16); map.size=Vector2(170,130); layer.add_child(map)
    var map_label:=Label.new(); map_label.text="N  •  MAP"; map_label.position=Vector2(28,24); layer.add_child(map_label)
    joy_base=ColorRect.new(); joy_base.color=Color(1,1,1,0.18); joy_base.position=Vector2(50,500); joy_base.size=Vector2(170,170); layer.add_child(joy_base)
    joy_knob=ColorRect.new(); joy_knob.color=Color(1,1,1,0.45); joy_knob.position=Vector2(105,555); joy_knob.size=Vector2(60,60); layer.add_child(joy_knob)

func _input(event):
    if event is InputEventScreenTouch:
        if event.pressed and event.position.x<400 and event.position.y>350:
            joy_touch=event.index
        elif event.pressed:
            cam_touch=event.index; last_cam_pos=event.position
        else:
            if event.index==joy_touch: joy_touch=-1; joy_vec=Vector2.ZERO; joy_knob.position=Vector2(105,555)
            if event.index==cam_touch: cam_touch=-1
    if event is InputEventScreenDrag:
        if event.index==joy_touch:
            var center:=Vector2(135,585)
            var d:Vector2=event.position-center
            if d.length()>70: d=d.normalized()*70
            joy_vec=d/70.0; joy_knob.position=center+d-Vector2(30,30)
        elif event.index==cam_touch:
            cam_yaw-=(event.position.x-last_cam_pos.x)*0.008
            cam_pitch=clamp(cam_pitch+(event.position.y-last_cam_pos.y)*0.005,0.08,1.0)
            last_cam_pos=event.position

func _process(delta):
    var input_vec:=joy_vec
    if Input.is_key_pressed(KEY_W): input_vec.y-=1
    if Input.is_key_pressed(KEY_S): input_vec.y+=1
    if Input.is_key_pressed(KEY_A): input_vec.x-=1
    if Input.is_key_pressed(KEY_D): input_vec.x+=1
    if input_vec.length()>0.12:
        var dir:=(Vector3(sin(cam_yaw),0,cos(cam_yaw))*input_vec.y + Vector3(cos(cam_yaw),0,-sin(cam_yaw))*input_vec.x)
        # joystick up = forward away from camera
        dir=(Vector3(-sin(cam_yaw),0,-cos(cam_yaw))*(-input_vec.y) + Vector3(cos(cam_yaw),0,-sin(cam_yaw))*input_vec.x)
        if dir.length()>0:
            dir=dir.normalized()
            player.position+=dir*5.5*delta
            player.position.x=clamp(player.position.x,-16,16)
            player.position.z=clamp(player.position.z,-100,100)
            player.rotation.y=lerp_angle(player.rotation.y,atan2(dir.x,dir.z),delta*10)
            walk_t+=delta*10
    else:
        walk_t=lerp(walk_t,0.0,delta*8)
    var swing=sin(walk_t)*0.55
    arm_l.rotation.x=swing; arm_r.rotation.x=-swing; leg_l.rotation.x=-swing; leg_r.rotation.x=swing
    var target=player.position+Vector3(0,1.8,0)
    var offset=Vector3(sin(cam_yaw)*cos(cam_pitch),sin(cam_pitch),cos(cam_yaw)*cos(cam_pitch))*8.0
    cam.position=target+offset; cam.look_at(target,Vector3.UP)
    var dist=int(player.position.distance_to(Vector3(12,0,-40)))
    gps_label.text="Turn right in %d m" % dist
