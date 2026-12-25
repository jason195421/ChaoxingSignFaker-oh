export class GlassCardColumnModifier implements AttributeModifier<ColumnAttribute> {
  private readonly radius: number;

  constructor(radius: number = 22) {
    this.radius = radius;
  }

  applyNormalAttribute(instance: ColumnAttribute): void {
    instance.backgroundColor($r('app.color.glass_surface'));
    instance.backgroundBlurStyle(BlurStyle.Thin);
    instance.border({ width: 1, color: $r('app.color.glass_border') });
    instance.borderRadius(this.radius);
    instance.shadow({ radius: 24, color: $r('app.color.glass_shadow'), offsetX: 0, offsetY: 10 });
  }
}

export class GlassCardRowModifier implements AttributeModifier<RowAttribute> {
  private readonly radius: number;

  constructor(radius: number = 22) {
    this.radius = radius;
  }

  applyNormalAttribute(instance: RowAttribute): void {
    instance.backgroundColor($r('app.color.glass_surface'));
    instance.backgroundBlurStyle(BlurStyle.Thin);
    instance.border({ width: 1, color: $r('app.color.glass_border') });
    instance.borderRadius(this.radius);
    instance.shadow({ radius: 24, color: $r('app.color.glass_shadow'), offsetX: 0, offsetY: 10 });
  }
}

export class GlassInputModifier implements AttributeModifier<TextInputAttribute> {
  applyNormalAttribute(instance: TextInputAttribute): void {
    instance.backgroundColor($r('app.color.glass_input'));
    instance.backgroundBlurStyle(BlurStyle.Thin);
    instance.border({ width: 1, color: $r('app.color.glass_border') });
    instance.borderRadius(16);
    instance.fontColor($r('app.color.text_primary'));
    instance.placeholderColor($r('app.color.text_secondary'));
  }
}

export class GlassTextAreaModifier implements AttributeModifier<TextAreaAttribute> {
  applyNormalAttribute(instance: TextAreaAttribute): void {
    instance.backgroundColor($r('app.color.glass_input'));
    instance.backgroundBlurStyle(BlurStyle.Thin);
    instance.border({ width: 1, color: $r('app.color.glass_border') });
    instance.borderRadius(16);
    instance.fontColor($r('app.color.text_primary'));
    instance.placeholderColor($r('app.color.text_secondary'));
  }
}

export class GlassPrimaryButtonModifier implements AttributeModifier<ButtonAttribute> {
  applyNormalAttribute(instance: ButtonAttribute): void {
    instance.linearGradient({
      angle: 135,
      colors: [['#5C9BFF', 0.0], ['#1A73E8', 0.55], ['#4B63F5', 1.0]]
    });
    instance.fontColor('#FFFFFF');
    instance.fontWeight(FontWeight.Medium);
    instance.borderRadius(16);
    instance.border({ width: 1, color: '#59FFFFFF' });
    instance.shadow({ radius: 18, color: '#401A73E8', offsetX: 0, offsetY: 8 });
  }
}

export class GlassSoftButtonModifier implements AttributeModifier<ButtonAttribute> {
  applyNormalAttribute(instance: ButtonAttribute): void {
    instance.backgroundColor($r('app.color.glass_accent_soft'));
    instance.backgroundBlurStyle(BlurStyle.Thin);
    instance.fontColor($r('app.color.primary'));
    instance.borderRadius(14);
    instance.border({ width: 1, color: $r('app.color.glass_border') });
  }
}

export class GlassNeutralButtonModifier implements AttributeModifier<ButtonAttribute> {
  applyNormalAttribute(instance: ButtonAttribute): void {
    instance.backgroundColor($r('app.color.glass_chip'));
    instance.backgroundBlurStyle(BlurStyle.Thin);
    instance.fontColor($r('app.color.text_primary'));
    instance.borderRadius(14);
    instance.border({ width: 1, color: $r('app.color.glass_border') });
  }
}

export class GlassDangerButtonModifier implements AttributeModifier<ButtonAttribute> {
  applyNormalAttribute(instance: ButtonAttribute): void {
    instance.linearGradient({
      angle: 135,
      colors: [['#FF7A6E', 0.0], ['#E5484D', 0.55], ['#D1345B', 1.0]]
    });
    instance.fontColor('#FFFFFF');
    instance.fontWeight(FontWeight.Medium);
    instance.borderRadius(16);
    instance.border({ width: 1, color: '#59FFFFFF' });
    instance.shadow({ radius: 18, color: '#33E5484D', offsetX: 0, offsetY: 8 });
  }
}

export class GlassDangerSoftButtonModifier implements AttributeModifier<ButtonAttribute> {
  applyNormalAttribute(instance: ButtonAttribute): void {
    instance.backgroundColor($r('app.color.glass_danger_soft'));
    instance.backgroundBlurStyle(BlurStyle.Thin);
    instance.fontColor('#D13438');
    instance.borderRadius(14);
    instance.border({ width: 1, color: $r('app.color.glass_border') });
  }
}

export const glassCardColumn: GlassCardColumnModifier = new GlassCardColumnModifier();
export const glassCardRow: GlassCardRowModifier = new GlassCardRowModifier();
export const glassSmallColumn: GlassCardColumnModifier = new GlassCardColumnModifier(16);
export const glassSmallRow: GlassCardRowModifier = new GlassCardRowModifier(18);
export const glassInput: GlassInputModifier = new GlassInputModifier();
export const glassTextArea: GlassTextAreaModifier = new GlassTextAreaModifier();
export const glassPrimaryButton: GlassPrimaryButtonModifier = new GlassPrimaryButtonModifier();
export const glassSoftButton: GlassSoftButtonModifier = new GlassSoftButtonModifier();
export const glassNeutralButton: GlassNeutralButtonModifier = new GlassNeutralButtonModifier();
export const glassDangerButton: GlassDangerButtonModifier = new GlassDangerButtonModifier();
export const glassDangerSoftButton: GlassDangerSoftButtonModifier = new GlassDangerSoftButtonModifier();
