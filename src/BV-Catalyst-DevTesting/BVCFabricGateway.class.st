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
	pending := CFabricEditorContract newQueue.
	editorSession := { Dictionary new. Dictionary new }
]

{ #category : 'processing' }
BVCFabricGateway >> deactivate [
	pending ifNotNil: [ pending reset ].
	super deactivate
]

{ #category : 'processing' }
BVCFabricGateway >> editorReady [
	^ owner notNil and: [ owner == CFabricLocalHost activeHost and: [ owner isRunning ] ]
]

{ #category : 'processing' }
BVCFabricGateway >> execute: request using: producer [
	| reply |
	pending ifNil: [ ^ self replyWith: #[] status: 503 ].
	(pending handles: request operation)
		ifFalse: [ ^ super execute: request using: producer ].
	reply := pending
			admit: request
			sessions: sessions
			ready: self editorReady.	"Admission queues work for the next owner turn. The deferred response
 can only signal completion after that turn has run."
	reply isReady
		ifFalse: [ (producer progressSignalForKey: #connectQuic)
				ifNotNil: [ :signal | signal signal ] ].
	^ reply
]

{ #category : 'running' }
BVCFabricGateway >> progressUsing: producer [
	super progressUsing: producer.
	(pending isNil or: [ pending outstanding = 0 ]) ifTrue: [ ^ self ].
	pending
		advanceWith: sessions
		ready: self editorReady
		execute: [ :op :bytes :subject :connection |
			owner
				editor: op
				bytes: bytes
				subject: subject
				session: editorSession
						, {connection.
								sessions} ]
		onError: [ :op :error |
			('Editor operation ' , op asString , ' failed ' , error class name asString)
				traceCr ]
]

{ #category : 'processing' }
BVCFabricGateway >> reset [
	pending ifNotNil: [ pending reset ].
	super reset
]

{ #category : 'processing' }
BVCFabricGateway >> retireConnection: connection [
	super retireConnection: connection.
	pending ifNotNil: [ pending retireConnection: connection ]
]
