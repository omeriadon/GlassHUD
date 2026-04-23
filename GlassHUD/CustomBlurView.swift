//
//  CustomBlurView.swift
//  GlassHUD
//
//  Created by Adon Omeri on 22/4/2026.
//


import AppKit
import SwiftUI
import MaterialView


let CustomBlurView = NSMaterialView.Effect(
	active: NSMaterialView.Effect.MaterialStyle(
		backgroundColor: NSColor.systemFill.withAlphaComponent(0.2),
		tintColor: NSColor.systemFill.withAlphaComponent(0.1),
		tintFilter: kCAFilterLightenBlendMode,
		saturationFactor: 1.8,
		brightnessFactor: 0.02,
		blurRadius: 8
	),
	rimColor: (inner: .white.withAlphaComponent(0.15), outer: .clear),
	rimWidth: (inner: 1, outer: 0)
)
