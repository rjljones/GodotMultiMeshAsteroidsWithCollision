class_name MultiMeshBodiesController
extends Node3D

###############
## 800 FPS ###
###############

const ASTEROID_MESHES: Array[Mesh] = [
	preload("res://meshes/asteroids/asteroid1.res"),
	preload("res://meshes/asteroids/asteroid2.res"),
	preload("res://meshes/asteroids/asteroid3.res"),
	preload("res://meshes/asteroids/medium_asteroid_1.res")
]

@export var generate: bool = false

##the actual size of the cube generated
@export var cube_half_size: float = 8000.0
##empty space in the middle, helps me personally for making a custom level in the middle
@export var cube_inner_half_size: float = 2000.0
##how many instances PER mesh, so if you have 4 meshes, this is 4 x 
@export var instance_count_per_mesh: int = 1000
##strange things happen if you mess with the scale too much, don't go above like 5
@export var scale_min: float = 1.0
##strange things happen if you mess with the scale too much, don't go above like 5
@export var scale_max: float = 2.0 

const ASTEROID_CUSTOM_OBSTACLE: PackedScene = preload("res://scenes/other_bodies/asteroid_custom_obstacle.tscn")

var small_sphere_shape: SphereShape3D = SphereShape3D.new()
var medium_sphere_shape: SphereShape3D = SphereShape3D.new()

# Its kinda hacky but this is the radius of the sphere for each mesh
# probably with of a more robust solution later
# of course you could even add a read collider that actually matches the asteroid shape, make something in blender etc
# but that is less performant
const SMALL_RADIUS: float = 7.5
const MEDIUM_RADIUS: float = 60.0

var asteroid_grids_array: Array = []
const grid_size: int = 3 # Could export var this if you wanted
var cell_width: float

var player_body: SpaceshipBody # This would need to be passed in from Bus
var current_player_grid_coords: Vector3i = Vector3i(-1, -1, -1)
var active_cells: Array = []


func _ready() -> void:
	if generate:
		generate_asteroids()


# probably don't need to do this every frame
var frame_counter: int = 0 #experimenting with frame counting instead of % modulo, apparently modulo is expensive.
func _process(_delta: float) -> void:
	if not player_body:
		return
	frame_counter += 1
	if frame_counter < 60:
		return
	frame_counter = 0
	
	var player_pos: Vector3 = player_body.global_transform.origin
	var new_grid_x: int = int(clamp(floor((player_pos.x + cube_half_size) / cell_width), 0, grid_size - 1))
	var new_grid_y: int = int(clamp(floor((player_pos.y + cube_half_size) / cell_width), 0, grid_size - 1))
	var new_grid_z: int = int(clamp(floor((player_pos.z + cube_half_size) / cell_width), 0, grid_size - 1))
	
	var new_coords: Vector3i = Vector3i(new_grid_x, new_grid_y, new_grid_z)
	
	if new_coords != current_player_grid_coords:
		current_player_grid_coords = new_coords
		
		# DISABLE
		for cell_coords: Vector3i in active_cells:
			var grid_x: int = cell_coords.x
			var grid_y: int = cell_coords.y
			var grid_z: int = cell_coords.z
			for body: SpaceObstacle in asteroid_grids_array[grid_x][grid_y][grid_z]:
				Functions.disable_enable_collision_layers(body,[1,3],false) # this is a helper function i made to make it "cleaner"
				body.process_mode = Node.PROCESS_MODE_DISABLED
		
		active_cells.clear()
		
		# ENABLE 
		for x in range(new_grid_x - 1, new_grid_x + 2):
			for y in range(new_grid_y - 1, new_grid_y + 2):
				for z in range(new_grid_z - 1, new_grid_z + 2):
					if x >= 0 and x < grid_size and \
					   y >= 0 and y < grid_size and \
					   z >= 0 and z < grid_size:
						
						active_cells.append(Vector3i(x, y, z))
						
						for body: SpaceObstacle in asteroid_grids_array[x][y][z]:
							body.process_mode = Node.PROCESS_MODE_INHERIT
							Functions.disable_enable_collision_layers(body,[1,3],true)



func generate_asteroids() -> void:

	small_sphere_shape.radius = SMALL_RADIUS
	medium_sphere_shape.radius = MEDIUM_RADIUS
	
	#################
	### 3D ARRAY  ###
	#################
	
	asteroid_grids_array.resize(grid_size)
	for x in range(grid_size):
		asteroid_grids_array[x] = Array()
		asteroid_grids_array[x].resize(grid_size)
		for y in range(grid_size):
			asteroid_grids_array[x][y] = Array()
			asteroid_grids_array[x][y].resize(grid_size)
			for z in range(grid_size):
				asteroid_grids_array[x][y][z] = []

	cell_width = (cube_half_size * 2.0) / float(grid_size)
	
	###########################
	###  GENERATE ASTEROIDS ###
	###########################
	
	for i in range(ASTEROID_MESHES.size()):
		var mesh_resource: Mesh = ASTEROID_MESHES[i]
		
		var multi_mesh_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
		multi_mesh_node.name = "AsteroidField_" + str(i + 1)
		self.add_child(multi_mesh_node)
		
		var mm: MultiMesh = MultiMesh.new()
		mm.mesh = mesh_resource
		
		#var material = StandardMaterial3D.new() #could use this but I've got a super simple performant shader to use
		#material.albedo_color = Color.NAVAJO_WHITE
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = load("res://shaders/vfx/Simple_Color_Shaded.gdshader")
		material.set_shader_parameter("albedo", Color.NAVAJO_WHITE)
		
		if mm.mesh.get_surface_count() > 0:
			mm.mesh.surface_set_material(0, material)
		
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = instance_count_per_mesh
		
		for j: int in range(instance_count_per_mesh):
			var t: Transform3D = Transform3D()
			
			var asteroid_pos: Vector3
			while true:
				var x: float = randf_range(-cube_half_size, cube_half_size)
				var y: float = randf_range(-cube_half_size, cube_half_size)
				var z: float = randf_range(-cube_half_size, cube_half_size)
				asteroid_pos = Vector3(x, y, z)
				
				if abs(asteroid_pos.x) > cube_inner_half_size or \
				   abs(asteroid_pos.y) > cube_inner_half_size or \
				   abs(asteroid_pos.z) > cube_inner_half_size:
					break
			
			t.origin = asteroid_pos
			
			var random_scale: float = snapped(randf_range(scale_min, scale_max), 0.1)
			t = t.scaled(Vector3(random_scale, random_scale, random_scale))
			
			t = t.rotated(Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized(), randf_range(0.0, TAU))

			mm.set_instance_transform(j, t)
			
			############################
			### STATIC BODY CREATION ###
			############################
			
			var static_body: SpaceObstacle = ASTEROID_CUSTOM_OBSTACLE.instantiate() as SpaceObstacle

			self.add_child(static_body) # needs to be on readied before can find collision shape
			
			static_body.transform = t
			static_body.scale = Vector3(random_scale, random_scale, random_scale)
			
			var collision_shape = static_body.collision_shape_3d
			if i < 3: #hacky solution to the size of the collision
				collision_shape.shape = small_sphere_shape
			else:
				collision_shape.shape = medium_sphere_shape

			
			
			var grid_x = int(clamp(floor((asteroid_pos.x + cube_half_size) / cell_width), 0, grid_size - 1))
			var grid_y = int(clamp(floor((asteroid_pos.y + cube_half_size) / cell_width), 0, grid_size - 1))
			var grid_z = int(clamp(floor((asteroid_pos.z + cube_half_size) / cell_width), 0, grid_size - 1))
			
			asteroid_grids_array[grid_x][grid_y][grid_z].append(static_body)
		
		multi_mesh_node.multimesh = mm
		mm.visible_instance_count = instance_count_per_mesh




#old version without enable disabling
#############
# 800 FPS ### 
#############
#
#const ASTEROID_MESHES: Array[Mesh] = [
	#preload("res://meshes/asteroids/asteroid1.res"),
	#preload("res://meshes/asteroids/asteroid2.res"),
	#preload("res://meshes/asteroids/asteroid3.res"),
	#preload("res://meshes/asteroids/medium_asteroid_1.res")
#]
#
#@export var generate: bool = false
#
#@export var cube_half_size: float = 8000.0
#@export var cube_inner_half_size: float = 2000.0
#@export var instance_count_per_mesh: int = 1000
#@export var scale_min: float = 1.0
#@export var scale_max: float = 2.0
#
#
#
#const ASTEROID_CUSTOM_OBSTACLE = preload("res://scenes/other_bodies/asteroid_custom_obstacle.tscn")
## Define the sphere shapes for our colliders
#var small_sphere_shape: SphereShape3D = SphereShape3D.new()
#var medium_sphere_shape: SphereShape3D = SphereShape3D.new()
#const SMALL_RADIUS: float = 10.0
#const MEDIUM_RADIUS: float = 75.0
#
#
## OK im happy this is set up perfect
#
## But now we have to find a way to seperate out transforms into a "grid" a 3 x 3 array
#
## so that I can batch disable/enable them when the player is inside a "grid"
#
##we would put static bodies in here, and somehow use vector maths to find out if the player 
## is inside one of these grids and if they are, then we disable all other grids but enable the static bodies
## inside the same grid.
##set up to help me visualize
#var asteroid_grids_array: Array = [
	#[[  ], [] ], [], [], #top left layer
	#[], [], [], #top middle layer
	#[], [], [],  #top right layer
	#
	#[], [], [], #middle left layer
	#[], [], [], #middle middle layer
	#[], [], [],  #middle right layer
	#
	#[], [], [], #bottom left layer
	#[], [], [], #bottom middle layer
	#[], [], [],  #bottom right layer
	#
#]
#var grid_size: int = 3 
#
#var all_asteroid_transforms: Array = []
#
#var player_body: SpaceshipBody
#
#func _process(delta: float) -> void:
	#player_body = Bus.player_body
#
#func _ready():
	#if generate == false:
		#return
#
	#small_sphere_shape.radius = SMALL_RADIUS
	#medium_sphere_shape.radius = MEDIUM_RADIUS
#
	#asteroid_grids_array.resize(grid_size)
	#for x in range(grid_size):
		#asteroid_grids_array[x] = []
		#asteroid_grids_array[x].resize(grid_size)
		#for y in range(grid_size):
			#asteroid_grids_array[x][y] = []
#
	#for i in range(ASTEROID_MESHES.size()):
		#var mesh_resource: Mesh = ASTEROID_MESHES[i]
		#
		#var multi_mesh_node = MultiMeshInstance3D.new()
		#multi_mesh_node.name = "AsteroidField_" + str(i + 1)
		#self.add_child(multi_mesh_node)
		#
		#var mm = MultiMesh.new()
		#mm.mesh = mesh_resource
		#
		#var material = StandardMaterial3D.new()
		#material.albedo_color = Color.NAVAJO_WHITE
		#
		#if mm.mesh.get_surface_count() > 0:
			#mm.mesh.surface_set_material(0, material)
		#
		#mm.transform_format = MultiMesh.TRANSFORM_3D
		#mm.instance_count = instance_count_per_mesh
		#
#
		#for j in range(instance_count_per_mesh):
			#var t = Transform3D()
			#
			#var asteroid_pos: Vector3
			#while true:
				#var x = randf_range(-cube_half_size, cube_half_size)
				#var y = randf_range(-cube_half_size, cube_half_size)
				#var z = randf_range(-cube_half_size, cube_half_size)
				#asteroid_pos = Vector3(x, y, z)
				#
				#if abs(asteroid_pos.x) > cube_inner_half_size or \
				   #abs(asteroid_pos.y) > cube_inner_half_size or \
				   #abs(asteroid_pos.z) > cube_inner_half_size:
					#break
			#
			#t.origin = asteroid_pos
			#
			## Inside the generation loop, after setting t.origin:
			#
			#var cell_width = (cube_half_size * 2.0) / float(grid_size)
			#var grid_x = int(clamp(floor((asteroid_pos.x + cube_half_size) / cell_width), 0, grid_size - 1))
			#var grid_y = int(clamp(floor((asteroid_pos.y + cube_half_size) / cell_width), 0, grid_size - 1))
			#var grid_z = int(clamp(floor((asteroid_pos.z + cube_half_size) / cell_width), 0, grid_size - 1))
			#
			#
			#var random_scale: float = snapped(randf_range(scale_min,scale_max),0.1)
			#t = t.scaled(Vector3(random_scale, random_scale, random_scale))
			#
			#t = t.rotated(Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized(), randf_range(0.0, TAU))
#
			## Store the transform for later use
			#mm.set_instance_transform(j, t)
			#all_asteroid_transforms.append([t, i, random_scale, [grid_x, grid_y, grid_z]])
		#
		#multi_mesh_node.multimesh = mm
		#mm.visible_instance_count = instance_count_per_mesh
	#
	#
	#
	#for transform_array: Array in all_asteroid_transforms:
		#var static_body = ASTEROID_CUSTOM_OBSTACLE.instantiate()
		#self.add_child(static_body)
		#static_body.set_collision_layer_value(1, true)
		#static_body.set_collision_mask_value(1,true)
		#static_body.transform = transform_array[0]
		#
		#
		#
		#var collision_shape = static_body.collision_shape_3d
		#
#
		#if transform_array[1] < 3: #simple hack for now
			#collision_shape.shape = small_sphere_shape
		#else:
			#collision_shape.shape = medium_sphere_shape
		#
		#
		#
		#static_body.scale = Vector3(transform_array[2],transform_array[2],transform_array[2])
		#
		#
