Class {
	#name : 'BVCFabricGateway',
	#superclass : 'CFabricGTGateway',
	#instVars : [
		'pending',
		'editorSession',
		'owner',
		'plotStore',
		'plotReceiver'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'plotting' }
BVCFabricGateway >> acknowledgePlotNotice: event on: connection [
	^ plotStore notNil and: [ plotStore acknowledge: event on: connection ]
]

{ #category : 'initialization' }
BVCFabricGateway >> bind: routes verifyWith: proof [
	super bind: routes verifyWith: proof.
	owner := CFabricLocalHost activeHost.
	pending := CFabricEditorContract newQueue.
	editorSession := { Dictionary new. Dictionary new }
]

{ #category : 'processing' }
BVCFabricGateway >> deactivate [
	plotStore ifNotNil: [ plotStore disconnectAll ].
	plotStore := plotReceiver := nil.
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
		ifFalse: [ reply := super execute: request using: producer.
			(plotStore notNil
				and: [ request operation = self authenticationOperation
						and: [ reply isReady and: [ reply response second = 0 ] ] ])
				ifTrue: [ [ self resumePlotNoticesFor: request connectionIdentifier ]
						on: Error
						do: [ :error | ('Plot delivery deferred: ' , error class name asString) traceCr ] ].
			^ reply ].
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

{ #category : 'plotting' }
BVCFabricGateway >> openPlots: aStore profile: profile partitions: partitions world: key grid: grid clock: clock create: create active: active receive: receiver [
	sessions ifNil: [ self error: 'Gateway not bound' ].
	plotStore ifNotNil: [ self error: 'Plotting already open' ].
	profile
		bindPlots: aStore
		partitions: partitions
		world: key
		grid: grid
		clock: clock
		sessions: sessions
		create: create
		active: active.
	plotReceiver := receiver.
	plotStore := aStore.
	^ plotStore
]

{ #category : 'running' }
BVCFabricGateway >> progressUsing: producer [
	super progressUsing: producer.
	plotStore
		ifNotNil: [ [ plotStore progress ]
				on: Error
				do: [ :error |
					('Plot checkpoint failed. Reopen plotting: ' , error class name asString)
						traceCr.
					plotStore disconnectAll.
					plotStore := plotReceiver := nil ] ].
	(pending isNil or: [ pending outstanding = 0 ]) ifTrue: [ ^ self ].
	pending
		advanceWith: sessions
		ready: self editorReady
		execute: [ :op :bytes :subject :connection |
			self withPlotWriterDo: [owner
				editor: op
				bytes: bytes
				subject: subject
				session: editorSession
						, {connection.
								sessions} ] ]
		onError: [ :op :error |
			('Editor operation ' , op asString , ' failed ' , error class name asString)
				traceCr ]
]

{ #category : 'processing' }
BVCFabricGateway >> reset [
	plotStore ifNotNil: [ plotStore disconnectAll ].
	pending ifNotNil: [ pending reset ].
	super reset
]

{ #category : 'plotting' }
BVCFabricGateway >> resumePlotNoticesFor: connection [
	plotStore ifNil: [ ^ false ].
	^ plotStore
		connect: connection
		receive: [ :event :details |
			plotReceiver
				value: connection
				value: event
				value: details ]
]

{ #category : 'processing' }
BVCFabricGateway >> retireConnection: connection [
	super retireConnection: connection.
	plotStore ifNotNil: [ plotStore disconnect: connection ].
	pending ifNotNil: [ pending retireConnection: connection ]
]

{ #category : 'plotting' }
BVCFabricGateway >> withPlotWriterDo: operation [
    "Make the running writer available only during this serialized editor turn."
    | leases key |
    plotStore ifNil: [ ^ operation value ].
    leases := editorSession first.
    key := plotStore key.
    leases at: key put: plotStore.
    ^ [operation value] ensure: [leases removeKey: key ifAbsent: []]
]
