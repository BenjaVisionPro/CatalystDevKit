Class {
	#name : 'BVCFabricActivity',
	#superclass : 'Object',
	#instVars : [
		'activity',
		'activitySession'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'private - macOS' }
BVCFabricActivity >> beginActivityOn: info selector: selector options: options reason: reason [
	"NSActivityUserInitiatedAllowingIdleSystemSleep uses a 64-bit NSUInteger."

	^ self
		ffiCall: #(void #* objc_msgSend #(void #* info #, void #* selector #, uint64 options #, void #* reason))
		module: ObjCLibrary
]

{ #category : 'private - macOS' }
BVCFabricActivity >> beginEditorActivity [
	"Keep serving the foreground editor when GT is in the background. Allow idle system sleep."

	| library info token |
	Smalltalk os isMacOS ifFalse: [ ^ self ].
	self endEditorActivity.
	library := ObjCLibrary uniqueInstance.
	info := self processInfo.
	token := self
			beginActivityOn: info
			selector: (library lookupSelector: 'beginActivityWithOptions:reason:')
			options: 16rEFFFFF
			reason: (library nsStringOf: 'Serving DevTesting on loopback').
	token isNull ifTrue: [ ^ self ].
	activitySession := Smalltalk session.
	activity := library sendMessage: (library lookupSelector: 'retain') to: token
]

{ #category : 'private - macOS' }
BVCFabricActivity >> endActivityOn: info selector: selector token: token [
	^ self
		ffiCall: #(void objc_msgSend #(void #* info #, void #* selector #, void #* token))
		module: ObjCLibrary
]

{ #category : 'private - macOS' }
BVCFabricActivity >> endEditorActivity [
	| library token |
	token := activity ifNil: [ ^ self ].
	activity := nil.
	activitySession == Smalltalk session ifFalse: [ ^ self ].
	activitySession := nil.
	library := ObjCLibrary uniqueInstance.
	[ self
		endActivityOn: self processInfo
		selector: (library lookupSelector: 'endActivity:')
		token: token ] ensure: [ library release: token ]
]

{ #category : 'testing' }
BVCFabricActivity >> isActive [
	^ activity notNil and: [ activitySession == Smalltalk session ]
]

{ #category : 'private - macOS' }
BVCFabricActivity >> processInfo [
	| library |
	library := ObjCLibrary uniqueInstance.
	^ library
		sendMessage: (library lookupSelector: 'processInfo')
		to: (library lookupClass: 'NSProcessInfo')
]
