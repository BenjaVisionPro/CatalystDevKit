"
I carry a verified editor request to the named Inventory service.
"
Class {
	#name : 'BVCDevTestingInventoryWork',
	#superclass : 'CRWorkUnit',
	#instVars : [
		'operation',
		'body',
		'identity'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'execution' }
BVCDevTestingInventoryWork class >> requiredCapabilities [
	^ {BVCDevTestingInventoryCapability}
]

{ #category : 'execution' }
BVCDevTestingInventoryWork class >> serviceClass [
	^ BVCDevTestingInventory
]

{ #category : 'execution' }
BVCDevTestingInventoryWork >> executeInContext: context [
	^ (context capability: BVCDevTestingInventoryCapability)
		replyTo: operation
		body: body
		for: identity
]

{ #category : 'execution' }
BVCDevTestingInventoryWork >> request: request for: subject [
	operation := request operation.
	body := request body copy.
	identity := subject copy
]
