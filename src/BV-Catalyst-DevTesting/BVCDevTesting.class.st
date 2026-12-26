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
	^ BVCFabricTarget install
]

{ #category : 'profiles' }
BVCDevTesting class >> subjects [
	^ #('editor-ada' 'editor-grace' 'jupiter-player')
]

{ #category : 'installation' }
BVCDevTesting >> directory: aDirectory [
	directory := aDirectory
]

{ #category : 'configuration' }
BVCDevTesting >> gateway [
	^ CCQuicConfiguration new
		identifier: #gateway; label: 'Fabric Gateway';
		nativeOptionsJson: self serverOptions;
		nativeProtocolVersion: 2;
		libraryPath: (directory / 'libcatalyst_connect.dylib') fullName;
		principal: CFabricHostContract runtimeName;
		allowedOperations: CFabricEditorMigration operations;
		applicationClass: BVCFabricGateway; yourself
]

{ #category : 'profiles' }
BVCDevTesting >> profile [
	^ STONJSON fromString: (directory / 'fabric.json') contents
]

{ #category : 'profiles' }
BVCDevTesting >> proofFor: name [
	| signIn proofs |
	signIn := STONJSON fromString: (directory / 'editor' / (name , '.json')) contents.
	proofs := signIn at: 'signInProofs'.
	((signIn at: 'gatewayName') = (self profile at: 'gatewayName')
		and: [ proofs size = 1 and: [ proofs first isString and: [
			CFabricHostContract accepts: 101 bytes: proofs first utf8Encoded ] ] ])
		ifFalse: [ self error: 'Invalid local Fabric sign-in' ].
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

{ #category : 'profiles' }
BVCDevTesting >> validateAccounts [
	CFabricEditorMigration accounts do: [ :name | | user |
		user := CUUsers getUser: name.
		((user notNil and: [ user userIdentifier ~= name or: [ user isSuperUser ] ])
			or: [ CUUsers allUsers anySatisfy: [ :each | each ~~ user and: [each userIdentifier = name] ] ])
			ifTrue: [ self error: 'Conflicting development user' ] ].
	self class subjects do: [ :name |
		(self subjectForProof: (self proofFor: name)) = name
			ifFalse: [ self error: 'Distinct development proofs required' ] ]
]

{ #category : 'profiles' }
BVCDevTesting >> verifiedAccount: bytes [
	| name account |
	name := self subjectForProof: bytes.
	name ifNil: [ ^ nil ].
	account := CUUsers getUser: (name = 'jupiter-player' ifTrue: [ 'Jupiter Jones' ] ifFalse: [ name ]).
	^ (account notNil and: [ account isSuperUser not and: [
		account userIdentifier = (name = 'jupiter-player'
			ifTrue: [ CFabricInstallation firstUserIdentifier ] ifFalse: [ name ]) ] ]) ifTrue: [ account ]
]
