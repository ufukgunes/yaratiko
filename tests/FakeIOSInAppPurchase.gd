extends RefCounted
## Tests: a stand-in for the iOS "IOSInAppPurchase" singleton (the interface of
## hrk4649/godot_ios_plugin_iap 0.4.0): request(kind, dictionary) returns 0 or
## 1, and the answers come with the response signal.

signal response(kind: String, data: Dictionary)

## The requests made: [kind, dictionary]
var requests: Array = []
## What request() returns (1: the plugin refused the request)
var reply := 0


func request(kind: String, data: Dictionary) -> int:
	requests.append([kind, data])
	return reply


func kinds() -> Array:
	return requests.map(func(r): return r[0])
