Class {
	#name : 'BVCFabricTarget',
	#superclass : 'Object',
	#instVars : [
		'name',
		'project',
		'configuration',
		'report'
	],
	#classVars : [
		'Lock',
		'Targets'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'profiles' }
BVCFabricTarget class >> addGemStone: label project: folder configuration: file [
	^ self addProfile: (Dictionary new at: 'kind' put: 'GemStone'; at: 'name' put: label;
		at: 'project' put: folder; at: 'configuration' put: file; yourself)
]

{ #category : 'profiles' }
BVCFabricTarget class >> addProfile: settings [
	| target |
	target := self fromProfile: settings.
	^ self lock critical: [ | file |
		file := self directory / 'targets' / (target name , '.json').
		(file exists or: [ self targets anySatisfy: [ :other |
			other name asLowercase = target name asLowercase or: [
				target isLocal not and: [ other project = target project and: [ other definition runtimeName = target definition runtimeName ] ] ] ] ])
			ifTrue: [ self error: 'Fabric name or GemStone project already registered' ].
		target isLocal ifFalse: [ target deploymentConfiguration ].
		file writeStreamDo: [ :out | STONJSON put: settings onStream: out ].
		Targets at: target name put: target.
		target ]
]

{ #category : 'profiles' }
BVCFabricTarget class >> createLocal: label [
	^ self addProfile: (Dictionary new at: 'kind' put: 'GT'; at: 'name' put: label; yourself)
]

{ #category : 'profiles' }
BVCFabricTarget class >> directory [
	^ FileLocator imageDirectory asFileReference parent / 'config' / 'DevTesting'
]

{ #category : 'creation' }
BVCFabricTarget class >> fromProfile: settings [
	^ (settings includesKey: 'definition')
		ifTrue: [ BVCDefinedTarget new initializeFrom: settings ]
		ifFalse: [ self new initializeFrom: settings ]
]

{ #category : 'profiles' }
BVCFabricTarget class >> install [
	| loaded |
	loaded := Dictionary new.
	(self directory / 'targets') ensureCreateDirectory files do: [ :file | | target |
		file extension = 'json' ifTrue: [
			target := self fromProfile: (STONJSON fromString: file contents).
			(target name = file basenameWithoutExtension and: [ (loaded includesKey: target name) not ])
				ifFalse: [ self error: 'Ambiguous Fabric profile' ].
			loaded at: target name put: target ] ].
	Targets := loaded.
	Targets at: 'DevTesting' ifAbsent: [ self createLocal: 'DevTesting' ].
	^ self targets
]

{ #category : 'profiles' }
BVCFabricTarget class >> lock [
	^ Lock ifNil: [ Lock := Mutex new ]
]

{ #category : 'creation' }
BVCFabricTarget class >> register: settings definitionFile: path [
	| profile file |
	profile := settings copy.
	path isEmpty ifFalse: [
		file := path asFileReference.
		(file isAbsolute and: [ file isFile ]) ifFalse: [ self error: 'Choose a deployment definition JSON file' ].
		profile at: 'definition' put: (CFabricDefinition from: (STONJSON fromString: file contents)) asDictionary ].
	^ self addProfile: profile
]

{ #category : 'profiles' }
BVCFabricTarget class >> settings [
	^ BVCDevTesting new directory: self directory; yourself
]

{ #category : 'profiles' }
BVCFabricTarget class >> targets [
	^ (Targets ifNil: [ Dictionary new ]) values asArray sorted: [ :a :b | a name < b name ]
]

{ #category : 'storage' }
BVCFabricTarget >> checkpoint: partitions [
	| snapshot |
	snapshot := STON
			toString: {self checkpointVersion.
					name.
					partitions}.
	(STON reader on: snapshot readStream; allowComplexMapKeys: true; next) third keys asSet = partitions keys asSet
		ifFalse: [ self error: 'Local snapshot did not round trip' ].
	self rotateSnapshot: snapshot at: self storeFile
]

{ #category : 'storage' }
BVCFabricTarget >> checkpointVersion [
	^ 1
]

{ #category : 'accessing' }
BVCFabricTarget >> configurationPath [
	^ configuration fullName
]

{ #category : 'deployment' }
BVCFabricTarget >> console [
	self isLocal ifTrue: [ self error: 'GemStone project required' ].
	(project / 'config' / 'bvc' / 'bvc_defaults') isFile ifFalse: [ self error: 'Missing BVC project configuration' ].
	^ self consoleClass new
		project: project executable: (self class settings profile at: 'bvc'); yourself
]

{ #category : 'accessing' }
BVCFabricTarget >> consoleClass [
	^ CFabricDeploymentConsole
]

{ #category : 'accessing' }
BVCFabricTarget >> definition [
	^ CFabricDefinition editor
]

{ #category : 'deployment' }
BVCFabricTarget >> deploy [
	"Only apply the reviewed configuration to a stopped, provisioned Stone."
	^ self class lock critical: [ | console placement accepted |
		placement := CFabricPlacement from: self deploymentConfiguration.
		console := self console.
		console requireStopped.
		report := nil.
		accepted := console run: {'runtime'. 'configure'. self definition runtimeName. configuration fullName}.
		report := console start.
		report := console awaitPlacement: placement version: (accepted at: 'configurationVersion') timeoutMillis: 45000 ]
]

{ #category : 'deployment' }
BVCFabricTarget >> deploymentConfiguration [
	| config |
	self console.
	configuration isFile ifFalse: [ self error: 'Choose a prepared Runtime STON configuration' ].
	config := CRRuntimeConfigurationCodec fromString: configuration contents.
	self validateConfiguration: config.
	config validate isValid ifFalse: [ self error: 'Invalid Fabric deployment configuration' ].
	^ config
]

{ #category : 'views' }
BVCFabricTarget >> details [
	| details |
	details := OrderedCollection with: {'Fabric'. name} with: {'Host'. self kind} with: {'Status'. self state}.
	details add: {'Tenant'. self definition tenant}; add: {'Application'. self definition application};
		add: {'Environment'. self definition environment}; add: {'Profile'. self definition profile};
		add: {'Owner ID'. self definition owner}; add: {'Player'. self definition player};
		add: {'Services'. ', ' join: (self definition services collect: #asString)};
		add: {'Service limit'. self definition serviceLimit}.
	self isLocal ifTrue: [
		details add: {'Gateway'. self class settings profile at: 'bind'};
			add: {'Local store'. self storeFile fullName}.
		self host ifNotNil: [ :h |
			h runtime configuration services do: [ :service |
				details add: {service label. service serviceClass name} ] ] ]
	ifFalse: [
		details add: {'BVC project'. project fullName}; add: {'Configuration'. self configurationPath};
			add: {'Runtime'. self definition runtimeName}; add: {'Gem ceiling'. self definition gemLimit}.
		report ifNotNil: [
			details add: {'Version'. report at: 'configurationVersion'}.
			(report at: 'workers') do: [ :worker | | process |
				process := worker at: 'process'.
				(process at: 'live') ifTrue: [
					(worker at: 'services') do: [ :service |
						details add: {service at: 'identifier'. (service at: 'state'), ' · PID ', (process at: 'pid') asString} ] ] ] ] ].
	^ details
]

{ #category : 'views' }
BVCFabricTarget >> gtFabricFor: view [
	<gtView>
	^ view columnedList title: 'Fabric'; priority: 1;
		items: [ self details ];
		column: 'Property' text: #first;
		column: 'Value' text: [ :row | row second asString ];
		yourself
]

{ #category : 'lifecycle' }
BVCFabricTarget >> host [
	| active |
	active := CFabricLocalHost activeHost.
	^ ((active isKindOf: BVCFabricLocalHost) and: [ active name = name ])
		ifTrue: [ active ]
]

{ #category : 'plotting' }
BVCFabricTarget >> importPlots: value for: key [
	| saved map |
	saved := (value isArray and: [value size = 2 and: [value first = #plotFileV1]])
		ifTrue: [self readPlots: value second] ifFalse: [value].
	(saved isArray and: [saved size = 4 and: [
		(#(1 2) includes: saved first) and: [saved second = key]]])
		ifFalse: [self error: 'Invalid legacy plotting snapshot'].
	map := STON reader on: saved fourth readStream; allowComplexMapKeys: true; next.
	map class == BVCArchitectPlotMap ifFalse: [self error: 'Invalid plot map'].
	saved first = 1 ifTrue: [map migrateGTSeconds].
	^ CFabricPlotRecord new restoreWorld: key revision: saved third map: map
]

{ #category : 'initialization' }
BVCFabricTarget >> initializeFrom: settings [
	| kind |
	name := settings at: 'name'.
	(name isString and: [ (name size between: 1 and: 40) and: [
		name allSatisfy: [ :ch | ch isAlphaNumeric or: [ '-_' includes: ch ] ] ] ])
		ifFalse: [ self error: 'Enter 1 to 40 letters, digits, dashes or underscores' ].
	kind := settings at: 'kind'.
	(#('GT' 'GemStone') includes: kind) ifFalse: [ self error: 'Unknown Fabric host' ].
	kind = 'GemStone' ifTrue: [
		project := (settings at: 'project') asFileReference.
		configuration := (settings at: 'configuration') asFileReference.
		(project isAbsolute and: [ configuration isAbsolute ])
			ifFalse: [ self error: 'Absolute BVC project and configuration paths required' ] ]
]

{ #category : 'accessing' }
BVCFabricTarget >> isLocal [
	^ project isNil
]

{ #category : 'accessing' }
BVCFabricTarget >> kind [
	^ self isLocal ifTrue: [ 'GT' ] ifFalse: [ 'GemStone' ]
]

{ #category : 'management' }
BVCFabricTarget >> managed [
	^ false
]

{ #category : 'accessing' }
BVCFabricTarget >> name [
	^ name
]

{ #category : 'activation' }
BVCFabricTarget >> newLocalInstallation: settings [
	| installation |
	settings validateAccounts.
	CFabricInstallation installDevelopment.
	installation := CFabricInstallation new initializeFor: (CUUsers getUser: 'Jupiter Jones').
	CFabricEditorMigration accounts do: [ :user |
		(CUUsers getUser: user) ifNil: [ CUUsers addUser: (CUUser new name: user; userIdentifier: user;
			isSuperUser: false; revision: 1; yourself) ].
		installation tenant grantPlayer: user to: user in: self definition application by: installation userIdentifier ].
	^ installation
]

{ #category : 'storage' }
BVCFabricTarget >> plotFile: token [
	((token isString and: [ token size between: 1 and: 36 ])
		and: [ token allSatisfy: [ :ch | ch isAlphaNumeric ] ])
		ifFalse: [ self error: 'Invalid plot checkpoint identifier' ].
	^ self storeFile parent / (name , '.' , token , '.plots.ston')
]

{ #category : 'accessing' }
BVCFabricTarget >> printOn: aStream [
	aStream nextPutAll: name; nextPutAll: ' · '; nextPutAll: self kind
]

{ #category : 'accessing' }
BVCFabricTarget >> project [
	^ project
]

{ #category : 'storage' }
BVCFabricTarget >> readCheckpoint [
	| file previous saved |
	file := self storeFile.
	previous := file withExtension: 'previous'.
	file isFile ifFalse: [ previous isFile ifFalse: [ ^ nil ]. file := previous ].
	saved := STON reader on: file contents readStream; allowComplexMapKeys: true; next.
	(saved first = self checkpointVersion and: [ saved second = name and: [
		saved third keys asSet = (self definition services collect: #asString) asSet ] ])
		ifFalse: [ self error: 'Incompatible local Fabric checkpoint' ].
	self restorePlotsIn: saved third.
	^ saved third
]

{ #category : 'storage' }
BVCFabricTarget >> readPlots: token [
	| file saved |
	file := self plotFile: token.
	file isFile
		ifFalse: [ (file withExtension: 'pending') isFile
				ifFalse: [ self error: 'Missing plot checkpoint' ].
			file := file withExtension: 'previous' ].
	file isFile ifFalse: [ self error: 'Missing plot checkpoint' ].
	saved := STON reader on: file contents readStream; allowComplexMapKeys: true; next.
	(saved size = 4
		and: [ saved first = #plotsV1
				and: [ saved second = name and: [ saved third = token ] ] ])
		ifFalse: [ self error: 'Mismatched plot checkpoint' ].
	^ saved fourth
]

{ #category : 'lifecycle' }
BVCFabricTarget >> refresh [
	self isLocal ifFalse: [ | response |
		response := [ self console status ] on: Error do: [ :error |
			(error messageText includesSubstring: 'No Runtime is registered with this name')
				ifFalse: [ report := nil. error pass ].
			Dictionary new at: 'state' put: 'unconfigured'; at: 'workers' put: #();
				at: 'configurationVersion' put: 0; yourself ].
		report := response ].
	^ self state
]

{ #category : 'storage' }
BVCFabricTarget >> restorePlotsIn: partitions [
	"Convert legacy data before exposing the world. Never write the source files."
	| devices |
	devices := (partitions at: 'inventory' ifAbsent: [ ^ self ])
		at: CFabricEditorContract storeKey ifAbsent: [ ^ self ].
	devices keys do: [ :slot |
		(slot isArray and: [slot size = 3 and: [slot last = #plotsV1]]) ifTrue: [
			| key record world map physical |
			key := slot first: 2.
			key second = CFabricFirstPlanet device ifFalse: [ self error: 'Invalid plot world' ].
			world := devices at: key.
			record := devices at: slot.
			record class == CFabricPlotRecord ifFalse: [
				record := self importPlots: record for: key ].
			record requireWorld: key grid: CFabricFirstPlanet plotGrid.
			map := record read: [:value | value].
			map restoreIndex.
			physical := ((STONJSON fromString: world second) at: 'devices')
				select: [:device | (device at: 'definition' ifAbsent: [nil]) = 'Beacon'].
			map checkBeaconDevices: (physical collect: [:device |
				{device at: 'owner'. CFabricFirstPlanet beaconCoordinates: device}]).
			record recover.
			devices at: slot put: record ] ]
]

{ #category : 'storage' }
BVCFabricTarget >> rotateSnapshot: snapshot at: destination [
	"Keep the same pending and previous file protocol for the complete profile."

	| file previous next |
	file := destination copy.
	next := file withExtension: 'pending'.
	previous := file withExtension: 'previous'.
	next ensureDelete.
	next writeStreamDo: [ :stream | stream nextPutAll: snapshot ].
	file isFile
		ifTrue: [ previous ensureDelete.
			file moveTo: previous ].
	next moveTo: destination
]

{ #category : 'lifecycle' }
BVCFabricTarget >> start [
	^ self class lock critical: [
		self isLocal
			ifTrue: [ BVCFabricLocalHost startProfile: self settings: self class settings ]
			ifFalse: [ report := self console start ] ]
]

{ #category : 'accessing' }
BVCFabricTarget >> state [
	self isLocal ifTrue: [ ^ self host ifNil: [ 'stopped' ] ifNotNil: [ :h | h runtime status asString ] ].
	^ report ifNil: [ 'unchecked' ] ifNotNil: [ :current | current at: 'state' ]
]

{ #category : 'lifecycle' }
BVCFabricTarget >> stop [
	^ self class lock critical: [
		self isLocal
			ifTrue: [ BVCFabricLocalHost stopProfile: name ]
			ifFalse: [ report := self console stop ] ]
]

{ #category : 'storage' }
BVCFabricTarget >> storeFile [
	^ self class directory / 'targets' / (name , '.ston')
]

{ #category : 'accessing' }
BVCFabricTarget >> summary [
	| count current |
	self isLocal ifTrue: [ ^ 'GT · ' , (self class settings profile at: 'bind') ].
	current := report.
	current ifNil: [ ^ 'GemStone · ' , project basename ].
	count := (current at: 'workers') count: [ :worker | (worker at: 'process') at: 'live' ].
	^ 'GemStone · v' , (current at: 'configurationVersion') asString , ' · ' ,
		count asString , (count = 1 ifTrue: [ ' Gem' ] ifFalse: [ ' Gems' ])
]

{ #category : 'validation' }
BVCFabricTarget >> validateConfiguration: config [
	| gateway |
	gateway := config services detect: [ :each | each identifier = #gateway ].
	gateway principal = self definition runtimeName ifFalse: [ self error: 'Gateway principal differs from deployment' ].
	self definition isEditor
		ifTrue: [ CFabricPlacement from: config ]
		ifFalse: [ self definition validateConfiguration: config ]
]
