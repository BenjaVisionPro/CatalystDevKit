Class {
	#name : 'BVCFabricLocalHost',
	#superclass : 'CFabricLocalHost',
	#instVars : [
		'profile',
		'partitions',
		'editorActivity'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'lifecycle' }
BVCFabricLocalHost class >> startProfile: target settings: settings [
	^ LifecycleMutex critical: [ | host development |
		ActiveHost ifNotNil: [ self error: 'Stop the active local Fabric first' ].
		development := target newLocalInstallation: settings.
		host := (self on: development) configureFor: target settings: settings; yourself.
		[ ActiveHost := host startRuntime.
		host awaitGateway.
		host ] on: Error do: [ :error |
			ActiveHost ifNotNil: [ [ host stopRuntime ] ensure: [ ActiveHost := nil ] ].
			error pass ] ]
]

{ #category : 'lifecycle' }
BVCFabricLocalHost class >> stopProfile: name [
	^ LifecycleMutex critical: [
		((ActiveHost isKindOf: self) and: [ ActiveHost name = name ])
			ifFalse: [ self error: 'This local Fabric is not running' ].
		ActiveHost stopRuntime.
		ActiveHost := nil ]
]

{ #category : 'plotting' }
BVCFabricLocalHost >> acknowledgePlotNotice: event on: connection [
	^ self isRunning
		and: [ gateway notNil and: [ gateway acknowledgePlotNotice: event on: connection ] ]
]

{ #category : 'configuration' }
BVCFabricLocalHost >> configureFor: target settings: settings [
	profile := target.
	runtime label: profile name.
	profile definition isEditor ifTrue: [
		self placement: CFabricPlacement services.
		self configureGateway: settings gateway verifyWith: [ :bytes :connection | settings verifiedAccount: bytes ].
		gatewayConfiguration applicationClass: BVCFabricGateway; readinessEnabled: true;
			allowedOperations: CFabricEditorContract operations; validateQuicConfiguration.
		^ self ].
	self placement: CFabricPlacement shared.
	self configureGateway: (settings gateway principal: profile definition runtimeName; yourself)
		verifyWith: [ :bytes :connection | | account |
			account := settings verifiedAccount: bytes.
			(account notNil and: [ account userIdentifier = installation userIdentifier ])
				ifTrue: [ account ] ]
]

{ #category : 'processing' }
BVCFabricLocalHost >> editor: code bytes: bytes subject: subject session: session [
	routes first worker = routes second worker ifFalse: [ ^ {403. #[]. false} ].
	^ CFabricEditorContract execute: code bytes: bytes subject: subject tenant: installation tenant
		inventory: routes second session: session
]

{ #category : 'lifecycle' }
BVCFabricLocalHost >> endEditorActivity [
	editorActivity ifNotNil: [
		[ editorActivity endEditorActivity ] ensure: [ editorActivity := nil ] ]
]

{ #category : 'initialization' }
BVCFabricLocalHost >> initializeMessaging [
	| saved |
	saved := partitions.
	partitions := Dictionary new.
	routes do: [ :route | installation tenant withDataFor: route do: [ :data |
		saved ifNotNil: [ data addAll: (saved at: route service) ].
		partitions at: route service put: data ] ].
	(saved isNil and: [ profile definition isEditor ]) ifTrue: [ CFabricEditorMigration
		install: (CFabricEditorExport snapshotFrom: BVCFabricTarget directory / 'inventory.ston')
		in: (partitions at: 'inventory') ].
	super initializeMessaging
]

{ #category : 'accessing' }
BVCFabricLocalHost >> name [
	^ profile name
]

{ #category : 'plotting' }
BVCFabricLocalHost >> openPlots: aStore for: worldOwner grid: grid create: create receive: receiver [
	"GT editor writer only. The world storage owner is independent of the connected applicant."

	| devices key |
	(self isRunning and: [ profile definition isEditor and: [ gateway notNil ] ])
		ifFalse: [ self error: 'Editor Gateway is unavailable' ].
	devices := (partitions at: 'inventory') at: CFabricEditorContract storeKey.
	key := {worldOwner.
			CFabricFirstPlanet device}.
	(devices includesKey: key) ifFalse: [ self error: 'Unknown editor world' ].
	^ gateway
		openPlots: aStore
		devices: devices
		world: key
		grid: grid
		clock: nil
		create: create
		checkpoint: [ self isRunning ifFalse: [ self error: 'Editor stopped' ].
			profile checkpoint: partitions ]
		receive: receiver
]

{ #category : 'accessing' }
BVCFabricLocalHost >> runtime [
	^ runtime
]

{ #category : 'lifecycle' }
BVCFabricLocalHost >> startRuntime [
	"An editor profile serves interactive Play while the GT window is in the background."
	(profile notNil and: [ profile definition isEditor ]) ifTrue: [
		editorActivity := BVCFabricActivity new ].
	^ [ editorActivity ifNotNil: [ editorActivity beginEditorActivity ].
		"Decode the local snapshot before Runtime opens the Gateway socket.
		Messaging installs these partitions once the service routes exist."
		routes ifNotNil: [ self error: 'Use one host per activation' ].
		partitions := profile readCheckpoint.
		super startRuntime ] ifCurtailed: [ self endEditorActivity ]
]

{ #category : 'lifecycle' }
BVCFabricLocalHost >> stopRuntime [
	| ready |
	ready := stages notNil.
	[ super stopRuntime.
	ready ifTrue: [ profile checkpoint: partitions ] ]
		ensure: [ self endEditorActivity ]
]
