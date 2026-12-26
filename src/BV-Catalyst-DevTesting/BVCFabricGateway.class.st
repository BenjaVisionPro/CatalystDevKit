Class {
	#name : 'BVCFabricGateway',
	#superclass : 'CFabricGTGateway',
	#instVars : [
		'pending',
		'editorSession',
		'owner'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'initialization' }
BVCFabricGateway >> bind: routes verifyWith: proof [
	super bind: routes verifyWith: proof.
	owner := CFabricLocalHost activeHost.
	pending := OrderedCollection new.
	editorSession := { Dictionary new. Dictionary new }
]

{ #category : 'processing' }
BVCFabricGateway >> execute: request using: producer [
	| connection subject reply |
	dispatchers ifNil: [ ^ self replyWith: #[] status: 503 ].
	(request operation between: 103 and: 124) ifFalse: [ ^ super execute: request using: producer ].
	connection := request connectionIdentifier.
	subject := sessions userIdentifierForConnection: connection.
	(subject isNil or: [ request isSubscription ]) ifTrue: [ ^ self replyWith: #[] status: 403 ].
	pending size >= 32 ifTrue: [ ^ self replyWith: #[] status: 429 ].
	reply := CCQuicDeferredResponse new.
	pending add: { connection. subject. request operation. request body copy. reply }.
	^ reply
]

{ #category : 'processing' }
BVCFabricGateway >> progressUsing: producer [
	| item result |
	super progressUsing: producer.
	(pending isNil or: [ pending isEmpty ]) ifTrue: [ ^ self ].
	item := pending removeFirst.
	(sessions userIdentifierForConnection: item first) = item second
		ifFalse: [ ^ item fifth complete: #[] status: 403 ].
	result := [ owner editor: item third bytes: item fourth subject: item second session: editorSession ]
		on: Error do: [ :e | {503. #[]. false} ].
	item fifth complete: result second status: result first
]

{ #category : 'processing' }
BVCFabricGateway >> reset [
	pending ifNotNil: [ pending removeAll ].
	super reset
]

{ #category : 'processing' }
BVCFabricGateway >> retireConnection: connection [
	pending ifNotNil: [ pending removeAllSuchThat: [ :item | item first = connection ] ].
	super retireConnection: connection
]
