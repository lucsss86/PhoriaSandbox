extends ALSRagdoll
## The supplied port's ragdoll is deliberately not instantiated for Phoria.
## Involuntary movement and recovery belong to the existing native runtime.
func _ready()->void:pass
func remember_animation(_delta:float)->void:pass
func start(momentum:Vector3,_recovery:Recovery=Recovery.MANUAL)->void:
	motor.request_native_reaction(momentum)
func reset()->void:state=State.INACTIVE
func blend_air_release(_delta:float)->void:pass
