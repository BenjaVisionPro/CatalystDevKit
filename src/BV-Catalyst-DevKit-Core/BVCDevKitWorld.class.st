Class {
	#name : 'BVCDevKitWorld',
	#superclass : 'GtWorld',
	#category : 'BV-Catalyst-DevKit-Core',
	#package : 'BV-Catalyst-DevKit-Core'
}

{ #category : 'accessing' }
BVCDevKitWorld class >> defaultTitle [
	^ OSPlatform current environment
		at: 'BVC_PROJECT_NAME'
		ifAbsent: [ 'BenjaVision Catalyst DevKit' ]
]

{ #category : 'initialization' }
BVCDevKitWorld >> defaultWorldElement [
	^ BVCDevKitWorldElement new
]

{ #category : 'initialization' }
BVCDevKitWorld >> initialize [
	super initialize.
	self updateWorldContent
]

{ #category : 'initialization' }
BVCDevKitWorld >> updateWorldContent [
	worldElement home updateWidget
]
