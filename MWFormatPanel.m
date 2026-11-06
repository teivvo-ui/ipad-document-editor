#import "MWFormatPanel.h"

NSString *const MWEditorLayoutPreference = @"MiniWriterEditorLayout";

@interface MWFormatPanel ()
@property (nonatomic, strong) NSMutableDictionary *actionsByTag;
@property (nonatomic, strong) NSMutableDictionary *buttonsByAction;
@property (nonatomic) NSInteger nextTag;
@property (nonatomic) NSInteger activeTab;
@property (nonatomic) CGSize lastRenderedSize;
@property (nonatomic) BOOL needsPanelRender;
@property (nonatomic, weak) UITextView *trackedTextView;
@end

@implementation MWFormatPanel

- (instancetype)initWithDelegate:(id<MWFormatPanelDelegate>)delegate {
    if ((self=[super initWithFrame:CGRectZero])) {
        _delegate=delegate;
        _layoutStyle=MWEditorLayoutSidebar;
        _expanded=YES;
        _activeTab=0;
        _needsPanelRender=YES;
        _actionsByTag=[NSMutableDictionary dictionary];
        _buttonsByAction=[NSMutableDictionary dictionary];
        self.backgroundColor=[UIColor colorWithWhite:.965 alpha:1];
        self.layer.borderColor=[UIColor colorWithWhite:.83 alpha:1].CGColor;
        self.layer.borderWidth=.5;
        self.clipsToBounds=YES;
    }
    return self;
}

- (void)setLayoutStyle:(MWEditorLayout)layoutStyle {
    if (_layoutStyle==layoutStyle) return;
    _layoutStyle=layoutStyle;
    _needsPanelRender=YES;
    [self setNeedsLayout];
}
- (void)setExpanded:(BOOL)expanded {
    if (_expanded==expanded) return;
    _expanded=expanded;
    _needsPanelRender=YES;
    [self setNeedsLayout];
}
- (UIColor *)ink { return [UIColor colorWithRed:.15 green:.21 blue:.30 alpha:1]; }
- (UIColor *)blue { return [UIColor colorWithRed:.12 green:.38 blue:.82 alpha:1]; }
- (UIColor *)lightBlue { return [UIColor colorWithRed:.86 green:.92 blue:1 alpha:1]; }

- (UILabel *)label:(NSString *)title frame:(CGRect)frame inView:(UIView *)container size:(CGFloat)size bold:(BOOL)bold {
    UILabel *label=[[UILabel alloc] initWithFrame:frame];
    label.text=title;
    label.textColor=bold?[self ink]:[UIColor colorWithWhite:.43 alpha:1];
    label.font=bold?[UIFont boldSystemFontOfSize:size]:[UIFont systemFontOfSize:size];
    label.adjustsFontSizeToFitWidth=YES;
    label.minimumScaleFactor=.8;
    [container addSubview:label];
    return label;
}
- (UIView *)ruleAtY:(CGFloat)y inView:(UIView *)container width:(CGFloat)width {
    UIView *v=[[UIView alloc] initWithFrame:CGRectMake(12,y,width-24,.5)];
    v.backgroundColor=[UIColor colorWithWhite:.83 alpha:1];
    [container addSubview:v];
    return v;
}
- (UIButton *)button:(NSString *)title action:(NSString *)action frame:(CGRect)frame inView:(UIView *)container {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];
    b.frame=frame;
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:[self ink] forState:UIControlStateNormal];
    [b setTitleColor:[self blue] forState:UIControlStateHighlighted];
    b.titleLabel.font=[UIFont systemFontOfSize:13];
    b.titleLabel.adjustsFontSizeToFitWidth=YES;
    b.titleLabel.minimumScaleFactor=.68;
    b.titleLabel.lineBreakMode=NSLineBreakByTruncatingTail;
    b.backgroundColor=[UIColor whiteColor];
    b.layer.cornerRadius=7;
    b.layer.borderColor=[UIColor colorWithWhite:.85 alpha:1].CGColor;
    b.layer.borderWidth=.6;
    if (action.length) {
        b.tag=++self.nextTag;
        self.actionsByTag[@(b.tag)]=action;
        NSMutableArray *items=self.buttonsByAction[action];
        if (!items) { items=[NSMutableArray array]; self.buttonsByAction[action]=items; }
        [items addObject:b];
        [b addTarget:self action:@selector(buttonPressed:) forControlEvents:UIControlEventTouchUpInside];
    }
    [container addSubview:b];
    return b;
}
- (void)buttonPressed:(UIButton *)sender {
    NSString *action=self.actionsByTag[@(sender.tag)];
    if (action.length) [self.delegate formatPanel:self didChooseAction:action fromView:sender];
}
- (void)tabPressed:(UIButton *)sender {
    NSInteger newTab=sender.tag-800;
    if (newTab<0 || newTab>3 || newTab==self.activeTab) return;
    self.activeTab=newTab;
    self.needsPanelRender=YES;
    [self setNeedsLayout];
}
- (void)tabsAtY:(CGFloat)y inView:(UIView *)container width:(CGFloat)width {
    NSArray *names=@[@"Inicio",@"Párrafo",@"Estilos",@"Más"];
    CGFloat total=MIN(width-24,540);
    CGFloat itemWidth=total/4;
    CGFloat left=(width-total)/2;
    for (NSUInteger i=0;i<names.count;i++) {
        BOOL active=(NSInteger)i==self.activeTab;
        UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];
        b.frame=CGRectMake(left+itemWidth*i,y,itemWidth-5,35);
        [b setTitle:names[i] forState:UIControlStateNormal];
        [b setTitleColor:active?[self blue]:[self ink] forState:UIControlStateNormal];
        b.titleLabel.font=active?[UIFont boldSystemFontOfSize:14]:[UIFont systemFontOfSize:14];
        b.backgroundColor=active?[self lightBlue]:[UIColor clearColor];
        b.layer.cornerRadius=9;
        b.tag=800+(NSInteger)i;
        [b addTarget:self action:@selector(tabPressed:) forControlEvents:UIControlEventTouchUpInside];
        [container addSubview:b];
    }
}
- (NSArray *)itemsForActiveTab {
    if (self.activeTab==1) return @[
        @[@"Izquierda",@"alignLeft",@76], @[@"Centro",@"alignCenter",@70],
        @[@"Derecha",@"alignRight",@74], @[@"Justificar",@"alignJustified",@84],
        @[@"Interlineado",@"chooseLineSpacing",@113],
        @[@"Espaciado",@"chooseParagraphSpacing",@100],
        @[@"Sangría −",@"decreaseIndent",@92], @[@"Sangría +",@"increaseIndent",@92],
        @[@"Viñetas",@"bulletList",@76], @[@"Numerada",@"numberedList",@90]
    ];
    if (self.activeTab==2) return @[
        @[@"Texto normal",@"styleNormal",@132],
        @[@"Título 1",@"styleHeading1",@116],
        @[@"Título 2",@"styleHeading2",@116],
        @[@"Quitar formato",@"clearCharacterFormatting",@154],
        @[@"Fuente…",@"chooseFont",@110], @[@"Tamaño…",@"chooseSize",@110]
    ];
    if (self.activeTab==3) return @[
        @[@"Color de texto",@"chooseTextColor",@137],
        @[@"Resaltado",@"chooseHighlight",@115],
        @[@"Buscar",@"findText",@88],
        @[@"Reemplazar",@"replaceText",@115],
        @[@"Zoom −",@"zoomOut",@89], @[@"Zoom +",@"zoomIn",@89],
        @[@"Deshacer",@"undoEdit",@93], @[@"Rehacer",@"redoEdit",@93]
    ];
    return @[
        @[@"Fuente ▾",@"chooseFont",@110], @[@"Tamaño ▾",@"chooseSize",@104],
        @[@"B",@"toggleBold",@40], @[@"I",@"toggleItalic",@40],
        @[@"U",@"toggleUnderline",@40],
        @[@"Color",@"chooseTextColor",@72], @[@"Resaltar",@"chooseHighlight",@92],
        @[@"Izquierda",@"alignLeft",@83], @[@"Centro",@"alignCenter",@73],
        @[@"Lista •",@"bulletList",@79], @[@"Lista 1.",@"numberedList",@80]
    ];
}
- (void)tabControlsAtY:(CGFloat)startY width:(CGFloat)width {
    CGFloat x=12,y=startY;
    CGFloat gap=6;
    for (NSArray *item in [self itemsForActiveTab]) {
        CGFloat buttonWidth=[item[2] floatValue];
        buttonWidth=MIN(buttonWidth,MAX(65,width-24));
        if (x+buttonWidth>width-10 && x>12) { x=12; y+=45; }
        [self button:item[0] action:item[1] frame:CGRectMake(x,y,buttonWidth,37) inView:self];
        x+=buttonWidth+gap;
    }
}
- (void)renderRibbon {
    [self tabsAtY:5 inView:self width:self.bounds.size.width];
    [self ruleAtY:44 inView:self width:self.bounds.size.width];
    [self tabControlsAtY:54 width:self.bounds.size.width];
}
- (void)renderBottom {
    CGFloat w=self.bounds.size.width;
    if (!self.expanded) {
        NSArray *items=@[
            @[@"B",@"toggleBold",@42],@[@"I",@"toggleItalic",@42],
            @[@"U",@"toggleUnderline",@42],@[@"Fuente",@"chooseFont",@95],
            @[@"Tamaño",@"chooseSize",@91],@[@"Lista •",@"bulletList",@83],
            @[@"Estilos",@"chooseStyles",@85],
            @[@"Herramientas ↑",@"expandPanel",@135]
        ];
        CGFloat x=MAX(10,(w-690)/2),y=7;
        for (NSArray *item in items) {
            CGFloat bw=[item[2] floatValue];
            if (x+bw>w-8) break;
            [self button:item[0] action:item[1] frame:CGRectMake(x,y,bw,39) inView:self];
            x+=bw+6;
        }
        return;
    }
    [self label:@"FORMATO DEL DOCUMENTO" frame:CGRectMake(15,6,220,18) inView:self size:11 bold:YES];
    [self button:@"Cerrar ↓" action:@"collapsePanel" frame:CGRectMake(w-115,4,100,30) inView:self];
    [self tabsAtY:34 inView:self width:w];
    [self ruleAtY:76 inView:self width:w];
    [self tabControlsAtY:86 width:w];
}
- (void)sidebarRow:(NSString *)title action:(NSString *)action y:(CGFloat)y inView:(UIView *)view width:(CGFloat)width {
    [self button:title action:action frame:CGRectMake(12,y,width-24,37) inView:view];
}
- (void)renderSidebar {
    CGFloat w=self.bounds.size.width;
    CGFloat h=self.bounds.size.height;
    UIScrollView *list=[[UIScrollView alloc] initWithFrame:CGRectMake(0,0,w,h)];
    list.backgroundColor=[UIColor colorWithWhite:.97 alpha:1];
    list.alwaysBounceVertical=YES;
    list.showsVerticalScrollIndicator=YES;
    [self addSubview:list];
    CGFloat y=14;
    [self label:@"Formato" frame:CGRectMake(16,y,w-32,28) inView:list size:20 bold:YES]; y+=40;
    [self label:@"TEXTO" frame:CGRectMake(16,y,w-30,20) inView:list size:11 bold:YES]; y+=24;
    [self sidebarRow:@"Tipo de letra     ▾" action:@"chooseFont" y:y inView:list width:w]; y+=43;
    [self sidebarRow:@"Tamaño de letra   ▾" action:@"chooseSize" y:y inView:list width:w]; y+=44;
    CGFloat q=(w-42)/3;
    [self button:@"B" action:@"toggleBold" frame:CGRectMake(12,y,q,39) inView:list];
    [self button:@"I" action:@"toggleItalic" frame:CGRectMake(21+q,y,q,39) inView:list];
    [self button:@"U" action:@"toggleUnderline" frame:CGRectMake(30+2*q,y,q,39) inView:list];
    y+=47;
    CGFloat half=(w-30)/2;
    [self button:@"Color" action:@"chooseTextColor" frame:CGRectMake(12,y,half,37) inView:list];
    [self button:@"Resaltado" action:@"chooseHighlight" frame:CGRectMake(18+half,y,half,37) inView:list];
    y+=49;
    [self ruleAtY:y inView:list width:w]; y+=14;
    [self label:@"PÁRRAFO" frame:CGRectMake(16,y,w-32,20) inView:list size:11 bold:YES]; y+=25;
    CGFloat quad=(w-42)/4;
    [self button:@"Izq." action:@"alignLeft" frame:CGRectMake(12,y,quad,36) inView:list];
    [self button:@"Cen." action:@"alignCenter" frame:CGRectMake(18+quad,y,quad,36) inView:list];
    [self button:@"Der." action:@"alignRight" frame:CGRectMake(24+quad*2,y,quad,36) inView:list];
    [self button:@"Just." action:@"alignJustified" frame:CGRectMake(30+quad*3,y,quad,36) inView:list];
    y+=43;
    [self sidebarRow:@"Interlineado     ▾" action:@"chooseLineSpacing" y:y inView:list width:w]; y+=43;
    [self sidebarRow:@"Espaciado de párrafo  ▾" action:@"chooseParagraphSpacing" y:y inView:list width:w]; y+=43;
    [self button:@"Sangría −" action:@"decreaseIndent" frame:CGRectMake(12,y,half,37) inView:list];
    [self button:@"Sangría +" action:@"increaseIndent" frame:CGRectMake(18+half,y,half,37) inView:list];
    y+=44;
    [self button:@"Viñetas •" action:@"bulletList" frame:CGRectMake(12,y,half,37) inView:list];
    [self button:@"Numerada 1." action:@"numberedList" frame:CGRectMake(18+half,y,half,37) inView:list];
    y+=49;
    [self ruleAtY:y inView:list width:w]; y+=14;
    [self label:@"ESTILOS" frame:CGRectMake(16,y,w-32,20) inView:list size:11 bold:YES]; y+=25;
    [self sidebarRow:@"Título 1" action:@"styleHeading1" y:y inView:list width:w]; y+=42;
    [self sidebarRow:@"Título 2" action:@"styleHeading2" y:y inView:list width:w]; y+=42;
    [self sidebarRow:@"Texto normal" action:@"styleNormal" y:y inView:list width:w]; y+=49;
    [self ruleAtY:y inView:list width:w]; y+=14;
    [self label:@"HERRAMIENTAS" frame:CGRectMake(16,y,w-32,20) inView:list size:11 bold:YES]; y+=25;
    [self sidebarRow:@"Buscar y reemplazar" action:@"replaceText" y:y inView:list width:w]; y+=42;
    [self sidebarRow:@"Quitar formato" action:@"clearCharacterFormatting" y:y inView:list width:w]; y+=42;
    [self button:@"Zoom −" action:@"zoomOut" frame:CGRectMake(12,y,half,37) inView:list];
    [self button:@"Zoom +" action:@"zoomIn" frame:CGRectMake(18+half,y,half,37) inView:list];
    y+=49;
    [self label:@"Ajustá el diseño desde la biblioteca." frame:CGRectMake(16,y,w-32,24) inView:list size:11 bold:NO]; y+=40;
    list.contentSize=CGSizeMake(w,y);
}
- (void)rebuildPanel {
    self.needsPanelRender=NO;
    for (UIView *child in [self.subviews copy]) [child removeFromSuperview];
    [self.actionsByTag removeAllObjects];
    [self.buttonsByAction removeAllObjects];
    self.nextTag=0;
    if (self.layoutStyle==MWEditorLayoutSidebar) [self renderSidebar];
    else if (self.layoutStyle==MWEditorLayoutRibbon) [self renderRibbon];
    else [self renderBottom];
    if (self.trackedTextView) [self refreshSelectionInTextView:self.trackedTextView];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.bounds.size.width<1 || self.bounds.size.height<1) return;
    if (self.needsPanelRender || !CGSizeEqualToSize(self.bounds.size,self.lastRenderedSize)) {
        self.lastRenderedSize=self.bounds.size;
        [self rebuildPanel];
    }
}
- (void)refreshSelectionInTextView:(UITextView *)textView {
    self.trackedTextView=textView;
    NSDictionary *attrs=textView.typingAttributes ?: @{};
    NSRange selected=textView.selectedRange;
    if (textView.attributedText.length) {
        NSUInteger pos=MIN(selected.location,textView.attributedText.length-1);
        attrs=[textView.attributedText attributesAtIndex:pos effectiveRange:NULL];
    }
    UIFont *font=attrs[NSFontAttributeName];
    UIFontDescriptorSymbolicTraits traits=font ? font.fontDescriptor.symbolicTraits : 0;
    NSDictionary *active=@{
        @"toggleBold": @((traits & UIFontDescriptorTraitBold)!=0),
        @"toggleItalic": @((traits & UIFontDescriptorTraitItalic)!=0),
        @"toggleUnderline": @([attrs[NSUnderlineStyleAttributeName] integerValue]!=0)
    };
    for (NSString *action in active) {
        BOOL selectedAction=[active[action] boolValue];
        for (UIButton *button in self.buttonsByAction[action]) {
            button.backgroundColor=selectedAction?[self lightBlue]:[UIColor whiteColor];
            [button setTitleColor:selectedAction?[self blue]:[self ink] forState:UIControlStateNormal];
        }
    }
}
@end
