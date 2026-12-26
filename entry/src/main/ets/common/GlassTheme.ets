export class GlassCardColumnModifier implements AttributeModifier<ColumnAttribute> {
  private readonly radius: number;

  constructor(radius: number = 18) {
    this.radius = radius;
  }

  applyNormalAttribute(instance: ColumnAttribute): void {
    instance.backgroundColor($r('app.color.card_background'));
    instance.borderRadius(this.radius);
  }
}

export class GlassCardRowModifier implements AttributeModifier<RowAttribute> {
  private readonly radius: number;

  constructor(radius: number = 18) {
    this.radius = radius;
  }

  applyNormalAttribute(instance: RowAttribute): void {
    instance.backgroundColor($r('app.color.card_background'));
    instance.borderRadius(this.radius);
  }
}

export class GlassInputModifier implements AttributeModifier<TextInputAttribute> {
  applyNormalAttribute(instance: TextInputAttribute): void {
    instance.backgroundColor($r('app.color.glass_input'));
    instance.border({ width: 1, color: $r('app.color.outline') });
    instance.borderRadius(4);
    instance.caretColor($r('app.color.primary'));
    instance.fontColor($r('app.color.text_primary'));
    instance.placeholderColor($r('app.color.text_secondary'));
  }
}

export class GlassTextAreaModifier implements AttributeModifier<TextAreaAttribute> {
  applyNormalAttribute(instance: TextAreaAttribute): void {
    instance.backgroundColor($r('app.color.glass_input'));
    instance.border({ width: 1, color: $r('app.color.outline') });
    instance.borderRadius(4);
    instance.caretColor($r('app.color.primary'));
    instance.fontColor($r('app.color.text_primary'));
    instance.placeholderColor($r('app.color.text_secondary'));
  }
}

export class GlassPrimaryButtonModifier implements AttributeModifier<ButtonAttribute> {
  applyNormalAttribute(instance: ButtonAttribute): void {
    instance.backgroundColor($r('app.color.primary'));
    instance.fontColor($r('app.color.on_primary'));
    instance.fontWeight(FontWeight.Medium);
    instance.borderRadius(28);
  }
}

export class GlassSoftButtonModifier implements AttributeModifier<ButtonAttribute> {
  applyNormalAttribute(instance: ButtonAttribute): void {
    instance.backgroundColor($r('app.color.primary_soft'));
    instance.fontColor($r('app.color.on_primary_soft'));
    instance.fontWeight(FontWeight.Medium);
    instance.borderRadius(28);
  }
}

export class GlassNeutralButtonModifier implements AttributeModifier<ButtonAttribute> {
  applyNormalAttribute(instance: ButtonAttribute): void {
    instance.backgroundColor(Color.Transparent);
    instance.fontColor($r('app.color.primary'));
    instance.borderRadius(28);
    instance.border({ width: 1, color: $r('app.color.outline') });
  }
}

export class GlassDangerButtonModifier implements AttributeModifier<ButtonAttribute> {
  applyNormalAttribute(instance: ButtonAttribute): void {
    instance.backgroundColor($r('app.color.danger'));
    instance.fontColor($r('app.color.on_danger'));
    instance.fontWeight(FontWeight.Medium);
    instance.borderRadius(28);
  }
}

export class GlassDangerSoftButtonModifier implements AttributeModifier<ButtonAttribute> {
  applyNormalAttribute(instance: ButtonAttribute): void {
    instance.backgroundColor($r('app.color.danger_soft'));
    instance.fontColor($r('app.color.danger'));
    instance.fontWeight(FontWeight.Medium);
    instance.borderRadius(28);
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
