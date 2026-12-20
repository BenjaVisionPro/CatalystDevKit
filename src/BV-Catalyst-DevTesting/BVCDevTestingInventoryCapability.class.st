"
I restrict the editor operations to the current Inventory activation.
"
Class {
	#name : 'BVCDevTestingInventoryCapability',
	#superclass : 'CRServiceBoundCapability',
	#instVars : [
		'epoch'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'execution' }
BVCDevTestingInventoryCapability class >> canBeGrantedToWorkUnitClass: aClass [
	^ aClass == BVCDevTestingInventoryWork
]

{ #category : 'execution' }
BVCDevTestingInventoryCapability >> bindService: inventory [
	super bindService: inventory.
	epoch := inventory resultEpoch
]

{ #category : 'execution' }
BVCDevTestingInventoryCapability >> replyTo: operation body: body for: identity [
	| bytes |
	(service isCurrentResultEpoch: epoch)
		ifFalse: [ ^ {#[].
				503} ].
	operation = 103
		ifTrue: [ body isEmpty
				ifFalse: [ ^ {#[].
						400} ].
			bytes := CGInventoryProfileGraph
					encodeReply: (service profileGraphForVerifiedUser: identity).
			^ bytes
				ifNil: [ {#[].
						422} ]
				ifNotNil: [ {bytes.
						0} ] ].
	^ (CGInventoryGateway on: service)
		replyToOperation: operation
		body: body
		forVerifiedUser: identity
]
