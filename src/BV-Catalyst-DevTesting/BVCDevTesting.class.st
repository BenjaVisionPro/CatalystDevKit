"
I configure the project-local, single-worker DevTesting runtime from private editor fixtures.
"
Class {
	#name : 'BVCDevTesting',
	#superclass : 'Object',
	#instVars : [
		'directory'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'installation' }
BVCDevTesting class >> install [
	^ self new
		directory: FileLocator imageDirectory asFileReference parent / 'config' / 'DevTesting';
		installIn: CRRuntimeRegistry default
]

{ #category : 'installation' }
BVCDevTesting class >> subjects [
	^ #('editor-ada' 'editor-grace')
]

{ #category : 'installation' }
BVCDevTesting >> configuration [
	| config services host |
	services := {CROrchestrationConfiguration default.
			CUUsersConfiguration new
				identifier: #users;
				label: 'Users';
				authoritative: true;
				yourself.
			CIInventoryConfiguration new
				identifier: #inventory;
				label: 'Inventory';
				serviceClass: BVCDevTestingInventory;
				inventorySnapshotPath: (directory / 'inventory.ston') fullName;
				authoritative: true;
				yourself.
			self gateway}.
	host := CRHostConfiguration new
			identifier: #editorEquip;
			label: 'Development';
			address: 'localhost';
			maxProcesses: 1;
			services: (services collect: #identifier);
			yourself.
	config := CRRuntimeConfiguration new
			label: 'DevTesting';
			services: services;
			topology: (CRTopologyConfiguration new
					hosts: {host};
					placementStrategyConfiguration: CRRoundRobinPlacementStrategyConfiguration new;
					yourself);
			yourself.
	config deployment
		serviceDeployments: (services
				collect: [ :service | 
					CRServiceDeploymentConfiguration new
						serviceIdentifier: service identifier;
						label: service label;
						initialCount: 1;
						yourself ]).
	config failureEvidenceConfiguration
		captureDebugArtifacts: false;
		ringBufferCapacity: 8.
	^ config
]

{ #category : 'installation' }
BVCDevTesting >> directory: aDirectory [
	directory := aDirectory
]

{ #category : 'installation' }
BVCDevTesting >> gateway [
	^ CCQuicConfiguration new
		identifier: #connect;
		label: 'Editor Gateway';
		nativeOptionsJson: self serverOptions;
		nativeProtocolVersion: 2;
		libraryPath: (directory / 'libcatalyst_connect.dylib') fullName;
		principal: 'editor-test';
		allowedOperations: #(101 102 103) , CGInventoryGateway operations;
		applicationClass: BVCDevTestingGateway;
		bindings: (#(users inventory)
				collect: [ :id | 
					CRServiceBindingConfiguration new
						identifier: id;
						serviceIdentifier: id;
						yourself ]);
		yourself
]

{ #category : 'installation' }
BVCDevTesting >> installIn: registry [
	| runtime |
	(registry runtimeNamed: 'DevTesting') ifNotNil: [ :existing | ^ existing ].
	(directory / 'libcatalyst_connect.dylib') isFile
		ifFalse: [ self error: 'Missing development Connect library' ].
	self validateAccounts.
	runtime := CRRuntime new
			comment: 'Prototype Gateway · Users and Gear Inventory';
			configure: self configuration;
			yourself.
	self class subjects
		do: [ :name | 
			(CUUsers getUser: name)
				ifNil: [ CUUsers
						addUser: (CUUser new
								name: name;
								userIdentifier: name;
								isSuperUser: false;
								revision: 1;
								yourself) ] ].
	^ registry register: runtime named: 'DevTesting'
]

{ #category : 'installation' }
BVCDevTesting >> profile [
	^ STONJSON fromString: (directory / 'gateway.json') contents
]

{ #category : 'installation' }
BVCDevTesting >> proofFor: name [
	| signIn proofs |
	signIn := STONJSON fromString: (directory / (name , '.json')) contents.
	proofs := signIn at: 'signInProofs'.
	((signIn at: 'gatewayName') = (self profile at: 'gatewayName')
		and: [ proofs size = 1
				and: [ proofs first isString and: [ proofs first isNotEmpty ] ] ])
		ifFalse: [ self error: 'Invalid development sign-in' ].
	^ proofs first utf8Encoded
]

{ #category : 'installation' }
BVCDevTesting >> serverOptions [
	| profile bind settings |
	profile := self profile.
	bind := profile at: 'bind'.
	((bind beginsWith: '127.0.0.1:')
		and: [ (bind allButFirst: 10) isAllDigits
				and: [ (bind allButFirst: 10) asInteger between: 1 and: 65535 ] ])
		ifFalse: [ self error: 'DevTesting requires a loopback Gateway' ].
	settings := Dictionary new
			at: 'role' put: 'server';
			at: 'bind' put: bind;
			at: 'server_name' put: (profile at: 'serverName');
			at: 'capacity' put: (profile at: 'capacity');
			at: 'connection_events' put: true;
			yourself.
	#(#('certificate' 'server.der') #('trusted_certificate' 'client.der') #('private_key' 'server-key.der'))
		do: [ :pair | 
			| path |
			path := directory / pair second.
			path isFile
				ifFalse: [ self error: 'Missing local development certificate or key' ].
			settings at: pair first put: path fullName ].
	^ STONJSON toString: settings
]

{ #category : 'installation' }
BVCDevTesting >> subjectForProof: bytes [
	| matches |
	matches := self class subjects
			select: [ :name | (self proofFor: name) = bytes ].
	^ matches size = 1 ifTrue: [ matches first ]
]

{ #category : 'installation' }
BVCDevTesting >> validateAccounts [
	| store |
	store := CIInventorySnapshotStore at: (directory / 'inventory.ston') fullName.
	self class subjects
		do: [ :name | 
			| user |
			(store allRowsForOwner: name)
				ifEmpty: [ self error: 'Missing saved Inventory for ' , name ].
			(self subjectForProof: (self proofFor: name)) = name
				ifFalse: [ self error: 'Distinct development proofs required' ].
			user := CUUsers getUser: name.
			((user notNil and: [ user userIdentifier ~= name or: [ user isSuperUser ] ])
				or: [ CUUsers allUsers
						anySatisfy: [ :each | each ~~ user and: [ each userIdentifier = name ] ] ])
				ifTrue: [ self error: 'Conflicting development user: ' , name ] ]
]
