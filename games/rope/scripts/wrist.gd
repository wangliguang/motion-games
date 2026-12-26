extends "res://addons/motion_game_core/runtime/motion_input.gd"
## 转腕时角速度方向持续变化。用每只手自己的前半圈投影驱动框架，
## 后半圈可让检测器复位，避免要求每圈停手或将回摆算两次。
var axis := Vector3.ZERO
var tangent := Vector3.ZERO
var last_sample := -1
var quiet_since := -1

func cancel() -> void:
	super.cancel()
	axis = Vector3.ZERO
	tangent = Vector3.ZERO
	quiet_since = -1
	last_sample = -1

func sample(rate: Vector3, ms: int) -> void:
	if not rate.is_finite(): return
	if not calibrated:
		super.sample(rate,ms)
		return
	if ms<=last_sample: return
	if ms-last_sample>detector.max_gap_ms: axis = Vector3.ZERO
	last_sample = ms
	var spin := rate-bias
	if spin.length()<=detector.release:
		if quiet_since<0: quiet_since = ms
		if ms-quiet_since>=160: axis = Vector3.ZERO
	else:
		quiet_since = -1
	if axis.is_zero_approx() and spin.length()>=detector.threshold:
		axis = spin.normalized()
		tangent = Vector3.ZERO
	var projected := spin.dot(axis)
	# 观察初始方向的切向分量。回转时先经过负半平面，回到起始
	# 射线后才允许重新触发，避免末圈接近起点时提前计数。
	if projected>0 and tangent.is_zero_approx() and spin.length()>detector.release:
		var lateral := spin-axis*projected
		if lateral.length()>0.30*spin.length(): tangent=lateral.normalized()
	if spin.dot(tangent)<-0.025*spin.length(): projected=0
	super.sample(bias+axis*maxf(0.0,projected),ms)
