"
I publish a development-only capability for the Gear service.
"
Class {
	#name : 'BVCDevTestingInventory',
	#superclass : 'CGInventoryService',
	#instVars : [
		'activity',
		'activitySession'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'private - macOS' }
BVCDevTestingInventory >> beginActivityOn: info selector: selector options: options reason: reason [
	"NSActivityUserInitiatedAllowingIdleSystemSleep uses a 64-bit NSUInteger."

	^ self
		ffiCall: #(void #* objc_msgSend #(void #* info #, void #* selector #, uint64 options #, void #* reason))
		module: ObjCLibrary
]

{ #category : 'private - macOS' }
BVCDevTestingInventory >> beginEditorActivity [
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
BVCDevTestingInventory >> endActivityOn: info selector: selector token: token [
	^ self
		ffiCall: #(void objc_msgSend #(void #* info #, void #* selector #, void #* token))
		module: ObjCLibrary
]

{ #category : 'private - macOS' }
BVCDevTestingInventory >> endEditorActivity [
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

{ #category : 'private - macOS' }
BVCDevTestingInventory >> processInfo [
	| library |
	library := ObjCLibrary uniqueInstance.
	^ library
		sendMessage: (library lookupSelector: 'processInfo')
		to: (library lookupClass: 'NSProcessInfo')
]

{ #category : 'execution' }
BVCDevTestingInventory >> start [
	self beginEditorActivity.
	[ super start.
	self
		provideCapability: BVCDevTestingInventoryCapability
		instance: (BVCDevTestingInventoryCapability service: self) ]
		ifCurtailed: [ self endEditorActivity ]
]

{ #category : 'execution' }
BVCDevTestingInventory >> stop [
	[ super stop ] ensure: [ self endEditorActivity ]
]
