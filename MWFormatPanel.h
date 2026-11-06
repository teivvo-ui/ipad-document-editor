#import <UIKit/UIKit.h>

// Preference values are stable across updates; missing preference defaults to sidebar.
FOUNDATION_EXPORT NSString *const MWEditorLayoutPreference;

typedef NS_ENUM(NSInteger, MWEditorLayout) {
    MWEditorLayoutRibbon = 0,
    MWEditorLayoutBottomPanel = 1,
    MWEditorLayoutSidebar = 2
};

@class MWFormatPanel;
@protocol MWFormatPanelDelegate <NSObject>
- (void)formatPanel:(MWFormatPanel *)panel didChooseAction:(NSString *)action fromView:(UIView *)source;
@end

@interface MWFormatPanel : UIView
@property (nonatomic, weak) id<MWFormatPanelDelegate> delegate;
@property (nonatomic) MWEditorLayout layoutStyle;
@property (nonatomic, getter=isExpanded) BOOL expanded;
- (instancetype)initWithDelegate:(id<MWFormatPanelDelegate>)delegate;
- (void)refreshSelectionInTextView:(UITextView *)textView;
@end
