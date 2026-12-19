extends Node
## Tests: a stand-in for the Play Billing plugin's BillingClient (its signal and method names).

signal connected
signal disconnected
signal connect_error(code: int, msg: String)
signal query_product_details_response(r: Dictionary)
signal query_purchases_response(r: Dictionary)
signal on_purchase_updated(r: Dictionary)
signal acknowledge_purchase_response(r: Dictionary)

var acknowledged: Array = []
var purchase_result := {"response_code": 0, "debug_message": ""}
var purchased_ids: Array = []
var connects := 0
var purchase_queries := 0


func start_connection() -> void:
	connects += 1


func query_product_details(_ids: PackedStringArray, _type: int) -> void:
	pass


func query_purchases(_type: int) -> void:
	purchase_queries += 1


func purchase(product_id: String) -> Dictionary:
	purchased_ids.append(product_id)
	return purchase_result


func acknowledge_purchase(token: String) -> void:
	acknowledged.append(token)
