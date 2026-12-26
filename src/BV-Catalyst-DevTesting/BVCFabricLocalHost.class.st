Class {
	#name : 'BVCFabricLocalHost',
	#superclass : 'CFabricLocalHost',
	#instVars : [
		'profile',
		'partitions'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'lifecycle' }
BVCFabricLocalHost class >> startProfile: target settings: settings [
	^ LifecycleMutex critical: [ | host development |
		ActiveHost ifNotNil: [ self error: 'Stop the active local Fabric first' ].
		settings validateAccounts.
		CFabricInstallation installDevelopment.
		development := CFabricInstallation new initializeFor: (CUUsers getUser: 'Jupiter Jones').
		CFabricEditorMigration accounts do: [ :name |
			(CUUsers getUser: name) ifNil: [ CUUsers addUser: (CUUser new name: name; userIdentifier: name;
				isSuperUser: false; revision: 1; yourself) ].
			development tenant grantPlayer: name to: name in: 'that-game' by: development userIdentifier ].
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

{ #category : 'accessing' }
BVCFabricLocalHost >> configureFor: target settings: settings [
	profile := target.
	runtime label: profile name.
	self placement: CFabricPlacement services.
	self configureGateway: settings gateway verifyWith: [ :bytes :connection | settings verifiedAccount: bytes ].
	gatewayConfiguration applicationClass: BVCFabricGateway;
		allowedOperations: CFabricEditorMigration operations; validateQuicConfiguration
]

{ #category : 'processing' }
BVCFabricLocalHost >> editor: code bytes: bytes subject: subject session: session [
	| tenant player |
	(routes first worker = routes second worker and: [
		(CFabricHostContract users: 208 bytes: #[1] subject: subject using: CUUsers) first = 0 ])
		ifFalse: [ ^ {403. #[]. false} ].
	tenant := installation tenant.
	player := tenant playerFor: subject in: installation developmentPlan application.
	^ tenant withDataFor: routes second do: [ :data |
		(CFabricPlayerInventory for: player in: data) editor: code bytes: bytes subject: subject
			devices: (data at: 'that-game/editor/v1') session: session ]
]

{ #category : 'initialization' }
BVCFabricLocalHost >> initializeMessaging [
	| saved |
	saved := profile readCheckpoint.
	partitions := Dictionary new.
	routes do: [ :route | installation tenant withDataFor: route do: [ :data |
		saved ifNotNil: [ data addAll: (saved at: route service) ].
		partitions at: route service put: data ] ].
	saved ifNil: [ CFabricEditorMigration
		install: (CFabricEditorExport snapshotFrom: BVCFabricTarget directory / 'inventory.ston')
		in: (partitions at: 'inventory') ].
	super initializeMessaging
]

{ #category : 'accessing' }
BVCFabricLocalHost >> name [
	^ profile name
]

{ #category : 'accessing' }
BVCFabricLocalHost >> runtime [
	^ runtime
]

{ #category : 'lifecycle' }
BVCFabricLocalHost >> stopRuntime [
	| ready |
	ready := stages notNil.
	super stopRuntime.
	ready ifTrue: [ profile checkpoint: partitions ]
]
