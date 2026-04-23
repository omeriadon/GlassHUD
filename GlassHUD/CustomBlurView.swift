import AppKit
import MaterialView

enum HUDMaterialConfiguration {
	// MARK: MaterialView parameters
	static var state: NSVisualEffectView.State = .active
	static var isWindowContentView: Bool = true
	static var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
	static var blendGroup: NSMaterialView.BlendGroup? = .global
	static var cornerRadius: CGFloat = 29
	static var cornerMask: CACornerMask = .all
	static var isEmphasized: Bool = false
	static var maskImage: NSImage? = nil
	static var usesContinuousCorners: Bool = true
	static var scale: CGFloat = 0.5
	static var reduceTransparencyOverride: Bool? = nil
	static var increaseContrastOverride: Bool? = nil

	// MARK: Color source
	static var useWindowSemanticColors: Bool = false

	// MARK: Active style parameters
	static var activeBackgroundAlpha: CGFloat = 0.22
	static var activeTintAlpha: CGFloat = 0.08
	static var activeBackgroundColor: NSColor = NSColor.rgbGray(gray: 0.12, alpha: 0.22)
	static var activeTintColor: NSColor = NSColor.rgbGray(gray: 0.06, alpha: 0.08)
	static var activeTintFilter: Any? = kCAFilterLightenBlendMode
	static var activeSaturationFactor: CGFloat? = 1.2
	static var activeBrightnessFactor: CGFloat? = 0
	static var activeBlurRadius: CGFloat? = 8
	static var activeBleedAmount: CGFloat? = 5

	// MARK: Optional emphasized style parameters
	static var useEmphasizedStyle: Bool = false
	static var emphasizedBackgroundAlpha: CGFloat = 0.5
	static var emphasizedTintAlpha: CGFloat = 0.6
	static var emphasizedBackgroundColor: NSColor = NSColor.rgbGray(gray: 0.24, alpha: 0.55)
	static var emphasizedTintColor: NSColor = NSColor.rgbGray(gray: 0.1, alpha: 0.6)
	static var emphasizedTintFilter: Any? = kCAFilterLightenBlendMode
	static var emphasizedSaturationFactor: CGFloat? = 2.0
	static var emphasizedBrightnessFactor: CGFloat? = 0
	static var emphasizedBlurRadius: CGFloat? = 30
	static var emphasizedBleedAmount: CGFloat? = 5

	// MARK: Optional reduced-transparency fallback parameters
	static var useReducedTransparencyStyle: Bool = false
	static var reducedTransparencyBackgroundAlpha: CGFloat = 1.0
	static var reducedTransparencyBackgroundColor: NSColor = NSColor.rgbGray(gray: 0.12, alpha: 1.0)
	static var reducedTransparencyTintColor: NSColor = .clear
	static var reducedTransparencyTintFilter: Any? = nil
	static var reducedTransparencySaturationFactor: CGFloat? = nil
	static var reducedTransparencyBrightnessFactor: CGFloat? = nil
	static var reducedTransparencyBlurRadius: CGFloat? = nil
	static var reducedTransparencyBleedAmount: CGFloat? = nil

	// MARK: Optional increased-contrast fallback parameters
	static var useIncreasedContrastStyle: Bool = false
	static var increasedContrastBackgroundAlpha: CGFloat = 1.0
	static var increasedContrastBackgroundColor: NSColor = NSColor(calibratedRed: 0.09804, green: 0.09804, blue: 0.09804, alpha: 1.0)
	static var increasedContrastTintColor: NSColor = .clear
	static var increasedContrastTintFilter: Any? = nil
	static var increasedContrastSaturationFactor: CGFloat? = nil
	static var increasedContrastBrightnessFactor: CGFloat? = nil
	static var increasedContrastBlurRadius: CGFloat? = nil
	static var increasedContrastBleedAmount: CGFloat? = nil

	// MARK: Rim parameters
	static var innerRimAlpha: CGFloat = 0.15
	static var innerRimColor: NSColor = .white.withAlphaComponent(0.15)
	static var outerRimColor: NSColor = .clear
	static var innerRimWidth: CGFloat = 1
	static var outerRimWidth: CGFloat = 0

	private static func semanticWindowColor(alpha: CGFloat) -> NSColor {
		NSColor(name: nil) { appearance in
			let _ = appearance
			return NSColor.windowBackgroundColor.withAlphaComponent(alpha)
		}
	}

	private static var resolvedActiveBackgroundColor: NSColor {
		useWindowSemanticColors ? semanticWindowColor(alpha: activeBackgroundAlpha) : activeBackgroundColor
	}

	private static var resolvedActiveTintColor: NSColor {
		useWindowSemanticColors ? semanticWindowColor(alpha: activeTintAlpha) : activeTintColor
	}

	private static var resolvedEmphasizedBackgroundColor: NSColor {
		useWindowSemanticColors ? semanticWindowColor(alpha: emphasizedBackgroundAlpha) : emphasizedBackgroundColor
	}

	private static var resolvedEmphasizedTintColor: NSColor {
		useWindowSemanticColors ? semanticWindowColor(alpha: emphasizedTintAlpha) : emphasizedTintColor
	}

	private static var resolvedReducedTransparencyBackgroundColor: NSColor {
		useWindowSemanticColors
			? semanticWindowColor(alpha: reducedTransparencyBackgroundAlpha)
			: reducedTransparencyBackgroundColor
	}

	private static var resolvedIncreasedContrastBackgroundColor: NSColor {
		useWindowSemanticColors
			? semanticWindowColor(alpha: increasedContrastBackgroundAlpha)
			: increasedContrastBackgroundColor
	}

	private static var resolvedInnerRimColor: NSColor {
		useWindowSemanticColors ? semanticWindowColor(alpha: innerRimAlpha) : innerRimColor
	}

	static var effect: NSMaterialView.Effect {
		NSMaterialView.Effect(
			active: .init(
				backgroundColor: resolvedActiveBackgroundColor,
				tintColor: resolvedActiveTintColor,
				tintFilter: activeTintFilter,
				saturationFactor: activeSaturationFactor,
				brightnessFactor: activeBrightnessFactor,
				blurRadius: activeBlurRadius,
				bleedAmount: activeBleedAmount
			),
			emphasized: useEmphasizedStyle
				? .init(
					backgroundColor: resolvedEmphasizedBackgroundColor,
					tintColor: resolvedEmphasizedTintColor,
					tintFilter: emphasizedTintFilter,
					saturationFactor: emphasizedSaturationFactor,
					brightnessFactor: emphasizedBrightnessFactor,
					blurRadius: emphasizedBlurRadius,
					bleedAmount: emphasizedBleedAmount
				)
				: nil,
			reducedTransparency: useReducedTransparencyStyle
				? .init(
					backgroundColor: resolvedReducedTransparencyBackgroundColor,
					tintColor: reducedTransparencyTintColor,
					tintFilter: reducedTransparencyTintFilter,
					saturationFactor: reducedTransparencySaturationFactor,
					brightnessFactor: reducedTransparencyBrightnessFactor,
					blurRadius: reducedTransparencyBlurRadius,
					bleedAmount: reducedTransparencyBleedAmount
				)
				: nil,
			increasedContrast: useIncreasedContrastStyle
				? .init(
					backgroundColor: resolvedIncreasedContrastBackgroundColor,
					tintColor: increasedContrastTintColor,
					tintFilter: increasedContrastTintFilter,
					saturationFactor: increasedContrastSaturationFactor,
					brightnessFactor: increasedContrastBrightnessFactor,
					blurRadius: increasedContrastBlurRadius,
					bleedAmount: increasedContrastBleedAmount
				)
				: nil,
			rimColor: (inner: resolvedInnerRimColor, outer: outerRimColor),
			rimWidth: (inner: innerRimWidth, outer: outerRimWidth)
		)
	}
}
