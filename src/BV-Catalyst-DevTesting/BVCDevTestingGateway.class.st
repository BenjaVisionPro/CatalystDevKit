"
Loopback editor adapter. I authenticate against Users and submit inventory work for the verified subject only.
"
Class {
	#name : 'BVCDevTestingGateway',
	#superclass : 'CUAuthenticatedQuicApplication',
	#instVars : [
		'users',
		'inventory',
		'directory',
		'pending'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'execution' }
BVCDevTestingGateway >> authenticationOperation [
	^ 101
]

{ #category : 'execution' }
BVCDevTestingGateway >> configure: configuration [
	super configure: configuration.
	directory := configuration libraryPath asFileReference parent.
	users := (configuration bindingNamed: #users) serviceIdentifier.
	inventory := (configuration bindingNamed: #inventory) serviceIdentifier.
	pending := Dictionary new
]

{ #category : 'execution' }
BVCDevTestingGateway >> execute: request asVerifiedUser: identity using: producer [
	| response work |
	response := CCQuicDeferredResponse new.
	work := BVCDevTestingInventoryWork new
			request: request for: identity;
			yourself.
	self
		submit: work
		to: inventory
		using: producer
		then: [ :answer | 
			answer
				ifNil: [ response complete: #[] status: 503 ]
				ifNotNil: [ response complete: answer first status: answer second ] ].
	^ response
]

{ #category : 'execution' }
BVCDevTestingGateway >> execute: request using: producer [
	| connection name response |
	request operation = self authenticationOperation
		ifFalse: [ ^ super execute: request using: producer ].
	connection := request connectionIdentifier.
	(request isSubscription
		or: [ (connection isInteger and: [ connection > 0 ]) not
				or: [ (pending includesKey: connection)
						or: [ (sessions userIdentifierForConnection: connection) notNil ] ] ])
		ifTrue: [ ^ self replyWith: #[] status: 403 ].
	name := (BVCDevTesting new
			directory: directory;
			yourself) subjectForProof: request body.
	name ifNil: [ ^ self replyWith: #[] status: 403 ].
	response := CCQuicDeferredResponse new.
	pending at: connection put: response.
	self
		submit: (CUGetUserWorkUnit named: name)
		to: users
		using: producer
		then: [ :user | 
			| subject |
			(pending at: connection ifAbsent: [ nil ]) == response
				ifTrue: [ pending removeKey: connection.
					(user notNil and: [ user name = name ])
						ifTrue: [ subject := sessions authenticate: user forConnection: connection ] ].
			subject
				ifNil: [ response complete: #[] status: 403 ]
				ifNotNil: [ response complete: subject utf8Encoded status: 0 ] ].
	^ response
]

{ #category : 'execution' }
BVCDevTestingGateway >> reset [
	super reset.
	pending ifNotNil: [ pending removeAll ]
]

{ #category : 'execution' }
BVCDevTestingGateway >> retireConnection: connection [
	pending removeKey: connection ifAbsent: [  ].
	super retireConnection: connection
]

{ #category : 'execution' }
BVCDevTestingGateway >> submit: work to: identifier using: producer then: respond [
	| result command envelope ticket |
	result := BVCDevTestingResult new.
	command := BVCDevTestingReply new
			result: result reply: respond;
			yourself.
	envelope := work asEnvelope
			serviceIdentifier: identifier;
			resultCompletion: result;
			yourself.
	ticket := producer submit: envelope completedBy: command.
	ticket ifNil: [ respond value: nil ]
]

{ #category : 'execution' }
BVCDevTestingGateway >> verifiedUserForProof: user connection: connection [
	"Only a finalized Users lookup can reach the session verifier."

	^ ((user isKindOf: CUUser)
		and: [ user isSuperUser not
				and: [ user name = user userIdentifier
						and: [ BVCDevTesting subjects includes: user name ] ] ]) ifTrue: [ user ]
]
