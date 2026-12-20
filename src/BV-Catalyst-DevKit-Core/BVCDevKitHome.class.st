Class {
	#name : 'BVCDevKitHome',
	#superclass : 'GtHome',
	#category : 'BV-Catalyst-DevKit-Core',
	#package : 'BV-Catalyst-DevKit-Core'
}

{ #category : 'initialization' }
BVCDevKitHome >> backgroundIcon [
	^ (BVCDevKitVectorIcons gray: #bvcServer) value asElement asScalableElement
		constraintsDo: [ :c | 
			c ignoreByLayout.
			c ignored horizontal alignCenterAt: 1.0.
			c ignored vertical alignCenterAt: 1.0 ];
		yourself
]

{ #category : 'accessing' }
BVCDevKitHome >> collectHomeSectionStencils [
	^ self homeSectionCollector
		fromObject: self;
		to: self class;
		collect
]

{ #category : 'building' }
BVCDevKitHome >> createVersionLabel [
	^ super createVersionLabel
		action: [ :button | 
			| database startPage |
			database := LeDatabasesRegistry default currentLoadedDefaultLogicalDatabase
					databaseNamed: 'BenjaVision Catalyst DevKit'.
			startPage := database pageNamed: 'About BVC DevKit'.
			GtWorldUtility
				showSpaceWithTitle: startPage title
				inPagerWith: [ startPage asLepiterPagePhlowTool asElementDo: [ :e | e ] ]
						asStencil
				from: button ];
		yourself
]

{ #category : 'building' }
BVCDevKitHome >> getStartedSection [
	<gtHomeSection>
	<gtExample>
	<noTest>
	^ BVCHomeMultiCardGetStartedSection new
]

{ #category : 'initialization' }
BVCDevKitHome >> initialize [
	super initialize.
	self addChildFirst: self backgroundIcon
]

{ #category : 'accessing' }
BVCDevKitHome >> versionLabelText [
	^ 'BenjaVision Catalyst ' , GtImage instance version versionString
]
