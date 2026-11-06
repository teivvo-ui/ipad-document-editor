#import "EditorController.h"
#import "DocumentStore.h"
#import "ExportController.h"
#import <math.h>
@interface EditorController () <UITextViewDelegate,UIScrollViewDelegate>
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIView *page;
@property (nonatomic, strong) UITextView *textView;
@property (nonatomic, strong) UIView *formatBar;
@property (nonatomic, strong) UILabel *footer;
@property (nonatomic, strong) UILabel *saveState;
@property (nonatomic) BOOL formatExpanded;
@property (nonatomic) BOOL dirty;
@property (nonatomic) CGFloat baseZoom;
@property (nonatomic, copy) NSString *pendingOpenError;
@property (nonatomic) BOOL loadFailed;
@end
@implementation EditorController
- (instancetype)initWithDocumentID:(NSString *)identifier { if ((self=[super init])) _identifier=[identifier copy]; return self; }
- (void)viewDidLoad {
    [super viewDidLoad]; self.view.backgroundColor=[UIColor colorWithWhite:.88 alpha:1];
    NSDictionary *record=[[DocumentStore shared] documentWithID:self.identifier]; self.title=record[@"title"];
    UIButton *name=[UIButton buttonWithType:UIButtonTypeSystem]; name.frame=CGRectMake(0,0,140,40); [name setTitle:self.title forState:UIControlStateNormal]; name.titleLabel.font=[UIFont boldSystemFontOfSize:16]; name.titleLabel.lineBreakMode=NSLineBreakByTruncatingTail; [name addTarget:self action:@selector(renameDocument) forControlEvents:UIControlEventTouchUpInside]; self.navigationItem.titleView=name;
    self.saveState=[[UILabel alloc] initWithFrame:CGRectMake(0,0,66,26)]; self.saveState.font=[UIFont systemFontOfSize:11]; self.saveState.textColor=[UIColor grayColor]; self.saveState.textAlignment=NSTextAlignmentRight; self.saveState.text=@"Guardado";
    UIBarButtonItem *undo=[[UIBarButtonItem alloc] initWithTitle:@"↶" style:UIBarButtonItemStylePlain target:self action:@selector(undoEdit)];
    UIBarButtonItem *export=[[UIBarButtonItem alloc] initWithTitle:@"Exportar" style:UIBarButtonItemStylePlain target:self action:@selector(showExport)];
    UIBarButtonItem *format=[[UIBarButtonItem alloc] initWithTitle:@"Aa+" style:UIBarButtonItemStylePlain target:self action:@selector(toggleFormat)];
    self.navigationItem.rightBarButtonItems=@[format,export,undo];
    self.formatBar=[[UIView alloc] init]; self.formatBar.backgroundColor=[UIColor whiteColor];
    self.formatBar.layer.borderColor=[UIColor colorWithWhite:.82 alpha:1].CGColor;
    self.formatBar.layer.borderWidth=.5;
    self.formatBar.layer.zPosition=10;
    self.scroll=[[UIScrollView alloc] init]; self.scroll.delegate=self; self.scroll.backgroundColor=[UIColor colorWithWhite:.88 alpha:1]; self.scroll.minimumZoomScale=.35; self.scroll.maximumZoomScale=2.0; [self.view addSubview:self.scroll];
    self.page=[[UIView alloc] initWithFrame:CGRectMake(0,0,595.28,841.89)]; self.page.backgroundColor=[UIColor whiteColor]; self.page.layer.borderColor=[UIColor colorWithWhite:.8 alpha:1].CGColor; self.page.layer.borderWidth=.5; [self.scroll addSubview:self.page];
    self.textView=[[UITextView alloc] initWithFrame:CGRectMake(56.69,56.69,481.9,728.5)]; self.textView.delegate=self; self.textView.scrollEnabled=NO; self.textView.backgroundColor=[UIColor clearColor]; self.textView.textContainerInset=UIEdgeInsetsZero; self.textView.textContainer.lineFragmentPadding=0; self.textView.font=[UIFont fontWithName:@"Helvetica" size:12]; self.textView.allowsEditingTextAttributes=YES; [self.page addSubview:self.textView];
    NSError *error=nil; NSAttributedString *saved=[[DocumentStore shared] loadDocument:self.identifier error:&error];
    if (saved) self.textView.attributedText=saved;
    else {
        self.loadFailed=YES;
        self.textView.editable=NO;
        self.pendingOpenError=[NSString stringWithFormat:@"No se pudo abrir el documento: %@. El archivo original permanece intacto.",error.localizedDescription ?: @"error de lectura"];
    }
    self.footer=[[UILabel alloc] init]; self.footer.backgroundColor=[UIColor colorWithWhite:.95 alpha:1]; self.footer.textColor=[UIColor grayColor]; self.footer.font=[UIFont systemFontOfSize:11]; self.footer.textAlignment=NSTextAlignmentCenter; [self.view addSubview:self.footer]; [self.footer addSubview:self.saveState];
    // Important: the toolbar must be above the scroll view, which otherwise obscures its buttons.
    [self.view addSubview:self.formatBar];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(appWillResign:) name:UIApplicationWillResignActiveNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardChanged:) name:UIKeyboardWillChangeFrameNotification object:nil];
    // Native formatting menu, not an overlapping custom bar on legacy iOS.
    self.formatBar.hidden=YES;
    [self updateFooter];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; [NSObject cancelPreviousPerformRequestsWithTarget:self]; }
- (void)viewDidAppear:(BOOL)animated { [super viewDidAppear:animated]; if (self.pendingOpenError) { NSString *message=self.pendingOpenError; self.pendingOpenError=nil; [self showError:message]; } else [self.textView becomeFirstResponder]; }
- (void)viewWillDisappear:(BOOL)animated { [super viewWillDisappear:animated]; [self saveNow]; }
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews]; CGFloat w=self.view.bounds.size.width,h=self.view.bounds.size.height;
    CGFloat barHeight=self.formatBar.hidden?0:(w<500?144:48);
    [self.view bringSubviewToFront:self.formatBar];
    self.formatBar.frame=CGRectMake(0,0,w,barHeight);
    self.formatBar.userInteractionEnabled=!self.formatBar.hidden;
    if (w<500) {
        NSArray *xs=@[@5,@44,@83,@122,@202,@5,@66,@135,@202,@244,@5,@92,@183];
        NSArray *widths=@[@37,@37,@37,@76,@76,@58,@66,@60,@38,@38,@84,@88,@68];
        for (NSUInteger i=0;i<MIN(self.formatBar.subviews.count,xs.count);i++) ((UIView *)self.formatBar.subviews[i]).frame=CGRectMake([xs[i] floatValue],i<5?3:(i<10?50:97),[widths[i] floatValue],42);
    } else {
        NSArray *xs=@[@5,@42,@79,@118,@181,@252,@311,@377,@433,@466,@504,@595,@684];
        NSArray *widths=@[@36,@36,@36,@62,@70,@58,@65,@55,@32,@32,@89,@87,@78];
        for (NSUInteger i=0;i<MIN(self.formatBar.subviews.count,xs.count);i++) ((UIView *)self.formatBar.subviews[i]).frame=CGRectMake([xs[i] floatValue],3,[widths[i] floatValue],42);
    }
    self.scroll.frame=CGRectMake(0,barHeight,w,h-barHeight-26);
    self.footer.frame=CGRectMake(0,h-26,w,26);
    self.saveState.frame=CGRectMake(w-74,0,66,26);
    CGFloat fit=MIN(1.0,(w-24)/595.28); if (fit<.35) fit=.35;
    if (fabs(self.baseZoom-fit)>.01) { self.baseZoom=fit; self.scroll.zoomScale=fit; self.scroll.minimumZoomScale=MAX(.35,fit*.75); }
    [self sizePage]; [self centerPage];
}
- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView { return self.page; }
- (void)scrollViewDidZoom:(UIScrollView *)scrollView { [self centerPage]; [self updateFooter]; }
- (void)centerPage {
    CGFloat x=MAX(12,(self.scroll.bounds.size.width-self.page.frame.size.width)/2);
    self.page.frame=CGRectMake(x,12,self.page.frame.size.width,self.page.frame.size.height);
    self.scroll.contentSize=CGSizeMake(MAX(self.scroll.bounds.size.width,self.page.frame.size.width+24),self.page.frame.size.height+24);
}
- (void)sizePage {
    CGFloat desired=MAX(728.5,[self.textView sizeThatFits:CGSizeMake(481.9,CGFLOAT_MAX)].height);
    self.textView.frame=CGRectMake(56.69,56.69,481.9,desired);
    self.page.bounds=CGRectMake(0,0,595.28,MAX(841.89,desired+113.38));
}
- (void)keyboardChanged:(NSNotification *)note {
    CGRect end=[note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGRect local=[self.view convertRect:end fromView:nil]; CGFloat overlap=MAX(0,CGRectGetMaxY(self.scroll.frame)-CGRectGetMinY(local));
    self.scroll.contentInset=UIEdgeInsetsMake(0,0,overlap,0); self.scroll.scrollIndicatorInsets=self.scroll.contentInset;
    [self keepCaretVisible];
}
- (void)keepCaretVisible {
    NSRange selection=self.textView.selectedRange;
    if (selection.location>self.textView.text.length) return;
    UITextPosition *position=[self.textView positionFromPosition:self.textView.beginningOfDocument offset:selection.location];
    CGRect caret=[self.textView caretRectForPosition:position]; CGRect inScroll=[self.textView convertRect:caret toView:self.scroll];
    [self.scroll scrollRectToVisible:CGRectInset(inScroll,-10,-60) animated:NO];
}
- (void)textViewDidChange:(UITextView *)textView { self.dirty=YES; self.saveState.text=@"Sin guardar"; [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(saveNow) object:nil]; [self performSelector:@selector(saveNow) withObject:nil afterDelay:.8]; [self sizePage]; [self centerPage]; [self updateFooter]; [self keepCaretVisible]; }
- (void)textViewDidChangeSelection:(UITextView *)textView {
    // On iOS 9 the old custom toolbar could reserve space without drawing
    // its children. Selection must not bring that invisible toolbar back.
    self.formatBar.hidden=YES;
    [self updateFooter];
}
- (void)appWillResign:(NSNotification *)note { [self saveNow]; }
- (void)saveNow {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(saveNow) object:nil];
    if (!self.dirty) return;
    NSError *error=nil;
    if ([[DocumentStore shared] saveDocument:[self.textView.attributedText copy] identifier:self.identifier error:&error]) { self.dirty=NO; self.saveState.text=@"Guardado"; }
    else { self.saveState.text=@"Error"; [self showError:error.localizedDescription ?: @"No se pudo guardar."]; }
}
- (void)showError:(NSString *)message {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Error" message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Aceptar" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)updateFooter {
    NSString *s=self.textView.text ?: @""; NSCharacterSet *spaces=[NSCharacterSet whitespaceAndNewlineCharacterSet]; NSInteger count=0;
    for (NSString *word in [s componentsSeparatedByCharactersInSet:spaces]) if (word.length) count++;
    self.footer.text=[NSString stringWithFormat:@"%ld palabras   ·   %.0f%%",(long)count,self.scroll.zoomScale*100];
}
- (void)renameDocument {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Nombre del documento" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f){ f.text=self.title; }];
    [a addAction:[UIAlertAction actionWithTitle:@"Guardar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [[DocumentStore shared] renameDocument:self.identifier title:a.textFields.firstObject.text]; self.title=[[DocumentStore shared] documentWithID:self.identifier][@"title"]; [(UIButton *)self.navigationItem.titleView setTitle:self.title forState:UIControlStateNormal]; [self.textView becomeFirstResponder]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil];
}
- (void)showExport { if (self.loadFailed) { [self showError:@"No se puede exportar un documento que no se pudo abrir."]; return; } [self saveNow]; if (self.dirty) return; ExportController *e=[[ExportController alloc] initWithContent:self.textView.attributedText title:self.title]; [self presentViewController:e animated:YES completion:nil]; }
- (void)undoEdit { [self.textView.undoManager undo]; }
- (void)redoEdit { [self.textView.undoManager redo]; }
- (void)toggleFormat {
    NSLog(@"[MiniWriter] Aa pressed: native format menu v0.2.2");
    UIAlertController *menu=[UIAlertController alertControllerWithTitle:@"Formato · 0.2.2"
        message:@"Seleccioná texto para cambiar una frase, o ubicá el cursor para aplicar el formato al escribir."
        preferredStyle:UIAlertControllerStyleActionSheet];
    [menu addAction:[UIAlertAction actionWithTitle:@"Texto: fuente, tamaño, negrita…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self performSelector:@selector(chooseTextTools) withObject:nil afterDelay:.35];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Párrafo: interlineado, sangría…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self performSelector:@selector(chooseParagraph) withObject:nil afterDelay:.35];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Estilos: normal, títulos…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self performSelector:@selector(chooseStyles) withObject:nil afterDelay:.35];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Más: colores, reemplazar…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self performSelector:@selector(chooseMore) withObject:nil afterDelay:.35];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self sheet:menu];
}
- (void)chooseTextTools {
    UIAlertController *menu=[UIAlertController alertControllerWithTitle:@"Formato de texto"
        message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [menu addAction:[UIAlertAction actionWithTitle:@"Negrita" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { [self toggleBold]; }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Cursiva" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { [self toggleItalic]; }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Subrayado" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { [self toggleUnderline]; }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Tipo de letra…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self performSelector:@selector(chooseFont) withObject:nil afterDelay:.35];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Tamaño de letra…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self performSelector:@selector(chooseSize) withObject:nil afterDelay:.35];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self sheet:menu];
}
- (UIButton *)tool:(NSString *)name x:(CGFloat)x width:(CGFloat)width selector:(SEL)selector {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem]; b.frame=CGRectMake(x,3,width,42); [b setTitle:name forState:UIControlStateNormal]; b.titleLabel.font=[UIFont systemFontOfSize:14];
    [b setTitleColor:[UIColor colorWithRed:.13 green:.31 blue:.55 alpha:1] forState:UIControlStateNormal];
    b.backgroundColor=[UIColor colorWithWhite:.97 alpha:1]; b.layer.cornerRadius=4;
    [b addTarget:self action:selector forControlEvents:UIControlEventTouchUpInside]; [self.formatBar addSubview:b]; return b;
}
- (void)buildFormatBar {
    self.formatBar.hidden=YES;
    [self tool:@"B" x:5 width:36 selector:@selector(toggleBold)]; [self tool:@"I" x:42 width:36 selector:@selector(toggleItalic)]; [self tool:@"U" x:79 width:36 selector:@selector(toggleUnderline)];
    [self tool:@"Fuente" x:118 width:62 selector:@selector(chooseFont)]; [self tool:@"Tamaño" x:181 width:70 selector:@selector(chooseSize)];
    [self tool:@"Título" x:252 width:58 selector:@selector(makeHeading)]; [self tool:@"Alinear" x:311 width:65 selector:@selector(chooseAlignment)];
    [self tool:@"Lista" x:377 width:55 selector:@selector(chooseList)]; [self tool:@"−" x:433 width:32 selector:@selector(zoomOut)]; [self tool:@"+" x:466 width:32 selector:@selector(zoomIn)];
    [self tool:@"Párrafo" x:504 width:89 selector:@selector(chooseParagraph)];
    [self tool:@"Estilos" x:595 width:87 selector:@selector(chooseStyles)];
    [self tool:@"Más" x:684 width:78 selector:@selector(chooseMore)];
}
- (void)changedFormat { self.dirty=YES; self.saveState.text=@"Sin guardar"; [self saveNow]; [self.textView becomeFirstResponder]; [self sizePage]; [self centerPage]; }
- (void)changeFont:(UIFont *(^)(UIFont *))block {
    NSRange range=self.textView.selectedRange;
    if (!range.length) { NSMutableDictionary *attrs=[self.textView.typingAttributes mutableCopy] ?: [NSMutableDictionary dictionary]; attrs[NSFontAttributeName]=block(attrs[NSFontAttributeName] ?: self.textView.font); self.textView.typingAttributes=attrs; return; }
    NSTextStorage *storage=self.textView.textStorage; NSMutableArray *edits=[NSMutableArray array];
    [storage enumerateAttribute:NSFontAttributeName inRange:range options:0 usingBlock:^(UIFont *font, NSRange part, BOOL *stop){ [edits addObject:@{ @"range":[NSValue valueWithRange:part], @"font":block(font ?: self.textView.font) }]; }];
    [storage beginEditing]; for (NSDictionary *edit in edits) [storage addAttribute:NSFontAttributeName value:edit[@"font"] range:[edit[@"range"] rangeValue]];
    [storage endEditing]; self.textView.selectedRange=range; [self changedFormat];
}
- (void)toggleTrait:(UIFontDescriptorSymbolicTraits)trait {
    [self changeFont:^UIFont *(UIFont *font){ UIFontDescriptor *desc=font.fontDescriptor; BOOL has=(desc.symbolicTraits & trait)!=0; UIFontDescriptor *next=[desc fontDescriptorWithSymbolicTraits:has?(desc.symbolicTraits & ~trait):(desc.symbolicTraits | trait)]; return next?[UIFont fontWithDescriptor:next size:font.pointSize]:font; }];
}
- (void)toggleBold { [self toggleTrait:UIFontDescriptorTraitBold]; }
- (void)toggleItalic { [self toggleTrait:UIFontDescriptorTraitItalic]; }
- (void)toggleUnderline {
    NSRange range=self.textView.selectedRange;
    if (!range.length) { NSMutableDictionary *attrs=[self.textView.typingAttributes mutableCopy] ?: [NSMutableDictionary dictionary]; attrs[NSUnderlineStyleAttributeName]=[attrs[NSUnderlineStyleAttributeName] integerValue] ? @0 : @1; self.textView.typingAttributes=attrs; return; }
    NSNumber *value=@1; if (range.location<self.textView.attributedText.length) value=[self.textView.attributedText attribute:NSUnderlineStyleAttributeName atIndex:range.location effectiveRange:NULL] ? @0 : @1;
    [self.textView.textStorage addAttribute:NSUnderlineStyleAttributeName value:value range:range]; self.textView.selectedRange=range; [self changedFormat];
}
- (void)sheet:(UIAlertController *)a {
    UIPopoverPresentationController *p=a.popoverPresentationController;
    if (p) {
        // Anchor to a visible view, never the hidden formatBar.
        p.sourceView=self.view;
        p.sourceRect=CGRectMake(MAX(1,CGRectGetWidth(self.view.bounds)-45),10,1,1);
        p.permittedArrowDirections=UIPopoverArrowDirectionUp;
    }
    [self presentViewController:a animated:YES completion:nil];
}

- (void)chooseFont {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Tipo de letra" message:@"Fuentes disponibles en este iPad" preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *fonts=@[
        @[@"Helvetica",@"Helvetica"], @[@"Arial",@"Arial"], @[@"Georgia",@"Georgia"],
        @[@"Times New Roman",@"TimesNewRomanPSMT"], @[@"Courier",@"Courier"],
        @[@"Avenir",@"Avenir-Book"], @[@"Palatino",@"Palatino-Roman"],
        @[@"Verdana",@"Verdana"], @[@"Trebuchet MS",@"TrebuchetMS"]
    ];
    for (NSArray *entry in fonts) {
        NSString *name=entry[1];
        if (![UIFont fontWithName:name size:12]) continue;
        [a addAction:[UIAlertAction actionWithTitle:entry[0] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
            [self changeFont:^UIFont *(UIFont *old) {
                UIFont *base=[UIFont fontWithName:name size:old.pointSize] ?: old;
                UIFontDescriptorSymbolicTraits traits=old.fontDescriptor.symbolicTraits & (UIFontDescriptorTraitBold|UIFontDescriptorTraitItalic);
                UIFontDescriptor *descriptor=[base.fontDescriptor fontDescriptorWithSymbolicTraits:traits];
                return descriptor ? [UIFont fontWithDescriptor:descriptor size:old.pointSize] : base;
            }];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self sheet:a];
}
- (void)setPointSize:(CGFloat)size {
    if (size<8 || size>72 || !isfinite(size)) { [self showError:@"Elegí un tamaño entre 8 y 72 puntos."]; return; }
    [self changeFont:^UIFont *(UIFont *old) { return [UIFont fontWithDescriptor:old.fontDescriptor size:size]; }];
}
- (void)presentCustomSizeAlert:(UIAlertController *)alert { [self presentViewController:alert animated:YES completion:nil]; }
- (void)chooseSize {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Tamaño de letra" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSNumber *size in @[@9,@10,@11,@12,@14,@16,@18,@20,@24,@28,@32,@36]) {
        [a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@ pt",size] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
            [self setPointSize:size.floatValue];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Otro tamaño…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        UIAlertController *custom=[UIAlertController alertControllerWithTitle:@"Tamaño personalizado" message:@"Entre 8 y 72 puntos" preferredStyle:UIAlertControllerStyleAlert];
        [custom addTextFieldWithConfigurationHandler:^(UITextField *field) { field.keyboardType=UIKeyboardTypeDecimalPad; field.placeholder=@"12"; }];
        [custom addAction:[UIAlertAction actionWithTitle:@"Aplicar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            NSString *number=[custom.textFields.firstObject.text stringByReplacingOccurrencesOfString:@"," withString:@"."];
            [self setPointSize:number.floatValue];
        }]];
        [custom addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
        [self performSelector:@selector(presentCustomSizeAlert:) withObject:custom afterDelay:.30];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self sheet:a];
}
- (NSRange)selectedParagraphs {
    NSString *s=self.textView.text; NSRange r=self.textView.selectedRange; if (r.location>s.length) r.location=s.length;
    return [s paragraphRangeForRange:r];
}
- (void)makeHeading { NSRange r=[self selectedParagraphs]; if (r.length) { [self.textView.textStorage addAttribute:NSFontAttributeName value:[UIFont boldSystemFontOfSize:20] range:r]; [self changedFormat]; } }
- (void)applyAlignment:(NSTextAlignment)alignment {
    NSRange r=[self selectedParagraphs]; if (!r.length) return;
    NSParagraphStyle *original=[self.textView.attributedText attribute:NSParagraphStyleAttributeName atIndex:MIN(r.location,self.textView.attributedText.length-1) effectiveRange:NULL];
    NSMutableParagraphStyle *style=[original mutableCopy] ?: [[NSMutableParagraphStyle alloc] init]; style.alignment=alignment;
    [self.textView.textStorage addAttribute:NSParagraphStyleAttributeName value:style range:r]; [self changedFormat];
}
- (void)chooseAlignment {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Alineación" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *names=@[@"Izquierda",@"Centrado",@"Derecha",@"Justificado"];
    NSArray *values=@[@(NSTextAlignmentLeft),@(NSTextAlignmentCenter),@(NSTextAlignmentRight),@(NSTextAlignmentJustified)];
    for (NSInteger i=0;i<4;i++) [a addAction:[UIAlertAction actionWithTitle:names[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [self applyAlignment:(NSTextAlignment)[values[i] integerValue]]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]]; [self sheet:a];
}
- (void)insertList:(BOOL)numbered {
    NSRange r=[self selectedParagraphs]; NSString *s=self.textView.text; if (r.location>s.length) return;
    NSArray *lines=[[s substringWithRange:r] componentsSeparatedByString:@"\n"];
    NSUInteger offset=r.location;
    NSMutableArray *positions=[NSMutableArray array];
    NSMutableArray *contents=[NSMutableArray array];
    for (NSString *line in lines) { if (offset<s.length || line.length) { [positions addObject:@(offset)]; [contents addObject:line]; } offset+=line.length+1; }
    if (!positions.count) { [positions addObject:@(r.location)]; [contents addObject:@""]; }
    NSRegularExpression *numberPattern=[NSRegularExpression regularExpressionWithPattern:@"^[0-9]+\\.\\t" options:0 error:nil];
    for (NSInteger i=(NSInteger)positions.count-1;i>=0;i--) {
        NSUInteger pos=[positions[i] unsignedIntegerValue]; NSString *line=contents[i];
        NSUInteger oldMarker=[line hasPrefix:@"•\t"]?2:0;
        if (!oldMarker) { NSTextCheckingResult *match=[numberPattern firstMatchInString:line options:0 range:NSMakeRange(0,line.length)]; if (match) oldMarker=match.range.length; }
        NSString *marker=numbered?[NSString stringWithFormat:@"%ld.\t",(long)(i+1)]:@"•\t";
        NSDictionary *attrs=pos<self.textView.textStorage.length ? [self.textView.textStorage attributesAtIndex:pos effectiveRange:NULL] : self.textView.typingAttributes;
        NSAttributedString *prefix=[[NSAttributedString alloc] initWithString:marker attributes:attrs ?: @{}];
        [self.textView.textStorage replaceCharactersInRange:NSMakeRange(pos,oldMarker) withAttributedString:prefix];
        NSRange paragraph=[self.textView.textStorage.string paragraphRangeForRange:NSMakeRange(pos,0)];
        NSParagraphStyle *oldStyle=attrs[NSParagraphStyleAttributeName];
        NSMutableParagraphStyle *style=[oldStyle mutableCopy] ?: [[NSMutableParagraphStyle alloc] init];
        style.firstLineHeadIndent=0; style.headIndent=36; style.defaultTabInterval=36;
        style.tabStops=@[[[NSTextTab alloc] initWithTextAlignment:NSTextAlignmentLeft location:36 options:@{}]];
        [self.textView.textStorage addAttribute:NSParagraphStyleAttributeName value:style range:paragraph];
    }
    [self changedFormat];
}
- (void)chooseList {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Lista" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:@"Viñetas" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self insertList:NO];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Numerada" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self insertList:YES];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]]; [self sheet:a];
}

// Paragraph edits operate on entire selected paragraphs; they never flatten the attributed text.
- (void)changeParagraph:(void (^)(NSMutableParagraphStyle *style))transform {
    NSRange original=self.textView.selectedRange;
    NSRange range=[self selectedParagraphs];
    if (range.length==0 || self.textView.textStorage.length==0) {
        NSMutableDictionary *attrs=[self.textView.typingAttributes mutableCopy] ?: [NSMutableDictionary dictionary];
        NSMutableParagraphStyle *style=[attrs[NSParagraphStyleAttributeName] mutableCopy] ?: [[NSMutableParagraphStyle alloc] init];
        transform(style);
        attrs[NSParagraphStyleAttributeName]=style;
        self.textView.typingAttributes=attrs;
        return;
    }
    NSMutableArray *edits=[NSMutableArray array];
    [self.textView.textStorage enumerateAttribute:NSParagraphStyleAttributeName inRange:range options:0 usingBlock:^(NSParagraphStyle *value,NSRange part,BOOL *stop) {
        NSMutableParagraphStyle *style=[value mutableCopy] ?: [[NSMutableParagraphStyle alloc] init];
        transform(style);
        [edits addObject:@{@"range":[NSValue valueWithRange:part],@"style":style}];
    }];
    [self.textView.textStorage beginEditing];
    for (NSDictionary *item in edits)
        [self.textView.textStorage addAttribute:NSParagraphStyleAttributeName value:item[@"style"] range:[item[@"range"] rangeValue]];
    [self.textView.textStorage endEditing];
    self.textView.selectedRange=original;
    [self changedFormat];
}
- (void)chooseLineSpacing {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Interlineado" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *labels=@[@"Sencillo (1,0)",@"1,15",@"1,5",@"Doble (2,0)"];
    NSArray *values=@[@1.0,@1.15,@1.5,@2.0];
    for (NSUInteger i=0;i<labels.count;i++) {
        CGFloat amount=[values[i] floatValue];
        [a addAction:[UIAlertAction actionWithTitle:labels[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [self changeParagraph:^(NSMutableParagraphStyle *style) { style.lineHeightMultiple=amount; }];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self sheet:a];
}
- (void)chooseParagraphSpacing {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Espaciado de párrafos" message:@"En puntos, antes y después de cada párrafo" preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *labels=@[@"Sin espacio",@"6 pt después",@"12 pt después",@"6 pt antes y después",@"12 pt antes y después"];
    NSArray *values=@[@[@0,@0],@[@0,@6],@[@0,@12],@[@6,@6],@[@12,@12]];
    for (NSUInteger i=0;i<labels.count;i++) {
        CGFloat before=[values[i][0] floatValue],after=[values[i][1] floatValue];
        [a addAction:[UIAlertAction actionWithTitle:labels[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [self changeParagraph:^(NSMutableParagraphStyle *style) { style.paragraphSpacingBefore=before; style.paragraphSpacing=after; }];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self sheet:a];
}
- (void)increaseIndent {
    [self changeParagraph:^(NSMutableParagraphStyle *style) {
        style.firstLineHeadIndent=MIN(240,style.firstLineHeadIndent+24);
        style.headIndent=MIN(240,style.headIndent+24);
    }];
}
- (void)decreaseIndent {
    [self changeParagraph:^(NSMutableParagraphStyle *style) {
        style.firstLineHeadIndent=MAX(0,style.firstLineHeadIndent-24);
        style.headIndent=MAX(0,style.headIndent-24);
    }];
}
- (void)chooseParagraph {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Formato de párrafo" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:@"Interlineado…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self performSelector:@selector(chooseLineSpacing) withObject:nil afterDelay:.30]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Espacio entre párrafos…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self performSelector:@selector(chooseParagraphSpacing) withObject:nil afterDelay:.30]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Alineación…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self performSelector:@selector(chooseAlignment) withObject:nil afterDelay:.35]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Listas…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self performSelector:@selector(chooseList) withObject:nil afterDelay:.35]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Aumentar sangría" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self increaseIndent]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Disminuir sangría" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self decreaseIndent]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self sheet:a];
}
- (void)applyDocumentStyle:(NSInteger)level {
    UIFont *font=level==1?[UIFont boldSystemFontOfSize:20]:(level==2?[UIFont boldSystemFontOfSize:16]:[UIFont fontWithName:@"Helvetica" size:12]);
    CGFloat after=level==1?12:(level==2?6:0);
    NSRange original=self.textView.selectedRange;
    NSRange range=[self selectedParagraphs];
    if (!range.length) {
        NSMutableDictionary *attrs=[self.textView.typingAttributes mutableCopy] ?: [NSMutableDictionary dictionary];
        attrs[NSFontAttributeName]=font;
        NSMutableParagraphStyle *style=[attrs[NSParagraphStyleAttributeName] mutableCopy] ?: [[NSMutableParagraphStyle alloc] init];
        style.paragraphSpacing=after;
        attrs[NSParagraphStyleAttributeName]=style;
        self.textView.typingAttributes=attrs;
        return;
    }
    [self.textView.textStorage addAttribute:NSFontAttributeName value:font range:range];
    self.textView.selectedRange=original;
    [self changeParagraph:^(NSMutableParagraphStyle *style) { style.paragraphSpacing=after; }];
}
- (void)chooseStyles {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Estilos de texto" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *names=@[@"Texto normal · 12 pt",@"Título 1 · 20 pt",@"Título 2 · 16 pt"];
    for (NSUInteger i=0;i<names.count;i++) {
        NSInteger level=(NSInteger)i;
        [a addAction:[UIAlertAction actionWithTitle:names[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self applyDocumentStyle:level]; }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self sheet:a];
}
- (void)applyCharacterAttribute:(NSString *)key value:(id)value {
    NSRange range=self.textView.selectedRange;
    if (!range.length) {
        NSMutableDictionary *attrs=[self.textView.typingAttributes mutableCopy] ?: [NSMutableDictionary dictionary];
        if (value) attrs[key]=value; else [attrs removeObjectForKey:key];
        self.textView.typingAttributes=attrs;
        return;
    }
    if (value) [self.textView.textStorage addAttribute:key value:value range:range];
    else [self.textView.textStorage removeAttribute:key range:range];
    self.textView.selectedRange=range;
    [self changedFormat];
}
- (void)chooseTextColor {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Color de texto" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *names=@[@"Negro",@"Gris oscuro",@"Azul oscuro",@"Rojo oscuro",@"Verde oscuro"];
    NSArray *colors=@[[UIColor blackColor],[UIColor darkGrayColor],
      [UIColor colorWithRed:.12 green:.27 blue:.53 alpha:1],
      [UIColor colorWithRed:.55 green:.15 blue:.17 alpha:1],
      [UIColor colorWithRed:.12 green:.39 blue:.29 alpha:1]];
    for (NSUInteger i=0;i<names.count;i++) {
        UIColor *color=colors[i];
        [a addAction:[UIAlertAction actionWithTitle:names[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [self applyCharacterAttribute:NSForegroundColorAttributeName value:color];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self sheet:a];
}
- (void)chooseHighlight {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Resaltado" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *names=@[@"Amarillo",@"Verde claro",@"Celeste",@"Quitar resaltado"];
    NSArray *colors=@[[UIColor colorWithRed:1 green:.95 blue:.49 alpha:1],
      [UIColor colorWithRed:.79 green:.95 blue:.72 alpha:1],
      [UIColor colorWithRed:.73 green:.88 blue:1 alpha:1],[NSNull null]];
    for (NSUInteger i=0;i<names.count;i++) {
        id choice=colors[i];
        [a addAction:[UIAlertAction actionWithTitle:names[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [self applyCharacterAttribute:NSBackgroundColorAttributeName value:choice==[NSNull null]?nil:choice];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self sheet:a];
}
- (void)replaceText {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Buscar y reemplazar" message:@"Reemplazar todas las coincidencias, conservando el formato de los demás fragmentos" preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *field) { field.placeholder=@"Buscar"; }];
    [a addTextFieldWithConfigurationHandler:^(UITextField *field) { field.placeholder=@"Reemplazar por"; }];
    [a addAction:[UIAlertAction actionWithTitle:@"Reemplazar todas" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *query=a.textFields[0].text ?: @"";
        NSString *replacement=a.textFields[1].text ?: @"";
        if (!query.length || self.loadFailed) return;
        NSString *content=[self.textView.text copy];
        NSMutableArray *matches=[NSMutableArray array];
        NSUInteger offset=0;
        while (offset<content.length && matches.count<10000) {
            NSRange hit=[content rangeOfString:query options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch range:NSMakeRange(offset,content.length-offset)];
            if (hit.location==NSNotFound || !hit.length) break;
            [matches addObject:[NSValue valueWithRange:hit]];
            offset=NSMaxRange(hit);
        }
        NSTextStorage *storage=self.textView.textStorage;
        [storage beginEditing];
        for (NSValue *value in [matches reverseObjectEnumerator]) {
            NSRange hit=value.rangeValue;
            NSDictionary *attrs=[storage attributesAtIndex:hit.location effectiveRange:NULL];
            NSAttributedString *part=[[NSAttributedString alloc] initWithString:replacement attributes:attrs ?: @{}];
            [storage replaceCharactersInRange:hit withAttributedString:part];
        }
        [storage endEditing];
        if (matches.count) [self textViewDidChange:self.textView];
        [self.textView becomeFirstResponder];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)clearCharacterFormatting {
    NSRange range=self.textView.selectedRange;
    UIFont *normal=[UIFont fontWithName:@"Helvetica" size:12] ?: [UIFont systemFontOfSize:12];
    if (!range.length) {
        NSMutableDictionary *attrs=[self.textView.typingAttributes mutableCopy] ?: [NSMutableDictionary dictionary];
        attrs[NSFontAttributeName]=normal;
        [attrs removeObjectForKey:NSUnderlineStyleAttributeName];
        [attrs removeObjectForKey:NSForegroundColorAttributeName];
        [attrs removeObjectForKey:NSBackgroundColorAttributeName];
        self.textView.typingAttributes=attrs;
        return;
    }
    NSTextStorage *storage=self.textView.textStorage;
    [storage beginEditing];
    [storage addAttribute:NSFontAttributeName value:normal range:range];
    for (NSString *key in @[NSUnderlineStyleAttributeName,NSForegroundColorAttributeName,NSBackgroundColorAttributeName])
        [storage removeAttribute:key range:range];
    [storage endEditing];
    self.textView.selectedRange=range;
    [self changedFormat];
}
- (void)chooseMore {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Más herramientas" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:@"Color de texto…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self performSelector:@selector(chooseTextColor) withObject:nil afterDelay:.30]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Resaltar texto…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self performSelector:@selector(chooseHighlight) withObject:nil afterDelay:.30]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Buscar y reemplazar…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self performSelector:@selector(replaceText) withObject:nil afterDelay:.30]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Quitar formato del texto" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self clearCharacterFormatting]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self sheet:a];
}

- (void)zoomIn { self.scroll.zoomScale=MIN(self.scroll.maximumZoomScale,self.scroll.zoomScale+.1); [self updateFooter]; }
- (void)zoomOut { self.scroll.zoomScale=MAX(self.scroll.minimumZoomScale,self.scroll.zoomScale-.1); [self updateFooter]; }
- (NSArray *)keyCommands {
    return @[[UIKeyCommand keyCommandWithInput:@"b" modifierFlags:UIKeyModifierCommand action:@selector(toggleBold)],
             [UIKeyCommand keyCommandWithInput:@"i" modifierFlags:UIKeyModifierCommand action:@selector(toggleItalic)],
             [UIKeyCommand keyCommandWithInput:@"u" modifierFlags:UIKeyModifierCommand action:@selector(toggleUnderline)],
             [UIKeyCommand keyCommandWithInput:@"z" modifierFlags:UIKeyModifierCommand action:@selector(undoEdit)],
             [UIKeyCommand keyCommandWithInput:@"z" modifierFlags:UIKeyModifierCommand|UIKeyModifierShift action:@selector(redoEdit)],
             [UIKeyCommand keyCommandWithInput:@"e" modifierFlags:UIKeyModifierCommand action:@selector(showExport)],
             [UIKeyCommand keyCommandWithInput:@"f" modifierFlags:UIKeyModifierCommand action:@selector(findText)],
             [UIKeyCommand keyCommandWithInput:@"f" modifierFlags:UIKeyModifierCommand|UIKeyModifierShift action:@selector(replaceText)]];
}
- (void)findText {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Buscar en documento" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f){ f.placeholder=@"Texto"; }];
    [a addAction:[UIAlertAction actionWithTitle:@"Buscar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){
        NSString *query=a.textFields.firstObject.text; if (!query.length) return;
        NSRange selected=self.textView.selectedRange; NSUInteger start=MIN(NSMaxRange(selected),self.textView.text.length);
        NSRange found=[self.textView.text rangeOfString:query options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch range:NSMakeRange(start,self.textView.text.length-start)];
        if (found.location==NSNotFound) found=[self.textView.text rangeOfString:query options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch];
        if (found.location!=NSNotFound) { self.textView.selectedRange=found; [self.textView scrollRangeToVisible:found]; [self keepCaretVisible]; }
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil];
}
@end
