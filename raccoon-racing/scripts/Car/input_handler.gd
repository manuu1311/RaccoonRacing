extends Node
class_name InputHandler

var player:Player
var controller:CarController
var specialtick:int=0

func setup(playerinst:Player,controllerinst:CarController)->void:
	player=playerinst
	controller=controllerinst

func _process(_delta: float) -> void:
	if not player.car.isSleep and not (player.car.jumpCurrheight>=1):
		controller.GetInput()
		if player.car.global_transform.determinant() < 0.0:
			var tmp := controller.right
			controller.right = controller.left
			controller.left = tmp
		##steering
		if controller.right:
			player.car.TurnLRight()
			player.car.CurrentState=Car.turnstate.RIGHT
		elif controller.left:
			player.car.TurnLeft()
			player.car.CurrentState=Car.turnstate.LEFT
		elif controller.cancelturn:
			player.car.CancelTurn()
			player.car.CurrentState=Car.turnstate.FORWARD
		##accelerating
		if controller.forward:
			player.car.Forward()
			player.car.IsAccelerating=true
		elif controller.brake:
			player.car.Backward()
			player.car.IsAccelerating=false
		else:
			player.car.Clearward()
		if controller.special:
			player.UseProp()
	if is_multiplayer_authority():
		player.AuthorityUpdate()
	player.Update()
	
