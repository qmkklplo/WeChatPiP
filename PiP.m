#import <UIKit/UIKit.h>
#import <AVKit/AVKit.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreVideo/CoreVideo.h>
@interface WCP:NSObject<AVPictureInPictureControllerDelegate,UIGestureRecognizerDelegate,AVPictureInPictureSampleBufferPlaybackDelegate>
@property(nonatomic,strong) AVPictureInPictureController *pip;
@property(nonatomic,strong) AVQueuePlayer *player;
@property(nonatomic,strong) AVPlayerLooper *looper;
@property(nonatomic,strong) AVSampleBufferDisplayLayer *layer;
@property(nonatomic,strong) NSTimer *frameTimer;
@property(nonatomic) int64_t frameNumber;
@property(nonatomic,weak) UIView *bar;
@property(nonatomic) BOOL announced;
@property(nonatomic,strong) UILongPressGestureRecognizer *gesture;
@end
@implementation WCP
-(UIWindow*)window { for(UIScene*s in UIApplication.sharedApplication.connectedScenes) if([s isKindOfClass:UIWindowScene.class]) for(UIWindow*w in ((UIWindowScene*)s).windows) if(w.isKeyWindow)return w; return nil; }
-(UITabBar*)find:(UIView*)v { if([v isKindOfClass:UITabBar.class])return (UITabBar*)v; for(UIView*c in v.subviews){UITabBar*b=[self find:c];if(b)return b;}return nil; }
-(void)scan { UIWindow*b=[self window];if(!b)return;if(!self.announced){self.announced=YES;[self toast:@"WeChatPiP V0.8 已加载"];}if(b==self.bar)return;[self.bar removeGestureRecognizer:self.gesture];self.bar=b;self.gesture=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(toggle:)];self.gesture.minimumPressDuration=.8;self.gesture.cancelsTouchesInView=YES;self.gesture.delegate=self;[b addGestureRecognizer:self.gesture]; }
-(BOOL)gestureRecognizer:(UIGestureRecognizer*)g shouldReceiveTouch:(UITouch*)t { CGPoint p=[t locationInView:self.bar];CGRect b=self.bar.bounds;CGFloat bottom=self.bar.safeAreaInsets.bottom;return p.x<b.size.width/4 && p.y>b.size.height-bottom-65 && p.y<b.size.height-bottom; }
-(BOOL)gestureRecognizer:(UIGestureRecognizer*)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer*)other {return NO;}
-(BOOL)gestureRecognizer:(UIGestureRecognizer*)g shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer*)other {return [other isKindOfClass:UILongPressGestureRecognizer.class];}
-(void)toast:(NSString*)s { UIWindow*w=[self window];UILabel*l=[UILabel new];l.text=s;l.textColor=UIColor.whiteColor;l.backgroundColor=[UIColor colorWithWhite:.12 alpha:.9];l.textAlignment=NSTextAlignmentCenter;l.layer.cornerRadius=12;l.clipsToBounds=YES;l.numberOfLines=0;l.font=[UIFont systemFontOfSize:14];l.frame=CGRectMake(20,(w.bounds.size.height-100)/2,w.bounds.size.width-40,100);[w addSubview:l];dispatch_after(dispatch_time(DISPATCH_TIME_NOW,10000*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[l removeFromSuperview];}); }
-(void)toggle:(UILongPressGestureRecognizer*)g { if(g.state!=UIGestureRecognizerStateBegan)return;BOOL e=![NSUserDefaults.standardUserDefaults boolForKey:@"WeChatPiP.enabled"];[NSUserDefaults.standardUserDefaults setBool:e forKey:@"WeChatPiP.enabled"];[[[UIImpactFeedbackGenerator alloc]initWithStyle:UIImpactFeedbackStyleLight]impactOccurred];[self toast:e?@"画中画已开启":@"画中画已关闭"];if(e)[self prepare];else{[self.pip stopPictureInPicture];self.pip=nil;[self.frameTimer invalidate];self.frameTimer=nil;[self.layer removeFromSuperlayer];self.layer=nil;self.looper=nil;self.player=nil;} }
-(void)prepare {
if(self.pip||![NSUserDefaults.standardUserDefaults boolForKey:@"WeChatPiP.enabled"]||!AVPictureInPictureController.isPictureInPictureSupported)return;
UIWindow*w=[self window];if(!w)return;
NSError*err=nil;[[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback mode:AVAudioSessionModeMoviePlayback options:AVAudioSessionCategoryOptionMixWithOthers error:&err];[[AVAudioSession sharedInstance] setActive:YES error:&err];
self.layer=[AVSampleBufferDisplayLayer new];self.layer.frame=CGRectMake(8,w.safeAreaInsets.top+8,160,90);self.layer.videoGravity=AVLayerVideoGravityResizeAspect;CMTimebaseRef tb=NULL;if(CMTimebaseCreateWithSourceClock(kCFAllocatorDefault,CMClockGetHostTimeClock(),&tb)==noErr){CMTimebaseSetTime(tb,kCMTimeZero);CMTimebaseSetRate(tb,1.0);self.layer.controlTimebase=tb;CFRelease(tb);}[w.layer addSublayer:self.layer];
AVPictureInPictureControllerContentSource*source=[[AVPictureInPictureControllerContentSource alloc]initWithSampleBufferDisplayLayer:self.layer playbackDelegate:self];
self.pip=[[AVPictureInPictureController alloc]initWithContentSource:source];self.pip.delegate=self;self.pip.requiresLinearPlayback=YES;self.pip.canStartPictureInPictureAutomaticallyFromInline=YES;
[self frame];self.frameTimer=[NSTimer scheduledTimerWithTimeInterval:.1 repeats:YES block:^(NSTimer*t){[self frame];}];
dispatch_after(dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC),dispatch_get_main_queue(),^{if(self.pip){BOOL possible=self.pip.isPictureInPicturePossible;BOOL audio=[[NSBundle.mainBundle objectForInfoDictionaryKey:@"UIBackgroundModes"] containsObject:@"audio"];[self toast:[NSString stringWithFormat:@"V0.8 PiP=%@ 后台音频=%@ 视频状态=%ld",possible?@"YES":@"NO",audio?@"YES":@"NO",(long)self.layer.status]];if(possible&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive)[self.pip startPictureInPicture];}});
}
-(void)frame {
if(!self.layer)return;
if(self.layer.status==AVQueuedSampleBufferRenderingStatusFailed)[self.layer flush];
if(!self.layer.readyForMoreMediaData)return;
CVPixelBufferRef b=NULL;NSDictionary*attrs=@{(id)kCVPixelBufferIOSurfacePropertiesKey:@{}};
if(CVPixelBufferCreate(kCFAllocatorDefault,320,180,kCVPixelFormatType_32BGRA,(__bridge CFDictionaryRef)attrs,&b)!=kCVReturnSuccess)return;
CVPixelBufferLockBaseAddress(b,0);for(int y=0;y<180;y++){uint32_t*r=(uint32_t*)((char*)CVPixelBufferGetBaseAddress(b)+y*CVPixelBufferGetBytesPerRow(b));for(int x=0;x<320;x++)r[x]=0xff123b29;}CVPixelBufferUnlockBaseAddress(b,0);
CMVideoFormatDescriptionRef f=NULL;CMSampleBufferRef sample=NULL;
if(CMVideoFormatDescriptionCreateForImageBuffer(kCFAllocatorDefault,b,&f)==noErr){CMSampleTimingInfo timing={CMTimeMake(1,10),self.layer.controlTimebase?CMTimebaseGetTime(self.layer.controlTimebase):CMTimeMake(self.frameNumber++,10),kCMTimeInvalid};if(CMSampleBufferCreateReadyWithImageBuffer(kCFAllocatorDefault,b,f,&timing,&sample)==noErr){CFArrayRef a=CMSampleBufferGetSampleAttachmentsArray(sample,true);if(a&&CFArrayGetCount(a))CFDictionarySetValue((CFMutableDictionaryRef)CFArrayGetValueAtIndex(a,0),kCMSampleAttachmentKey_DisplayImmediately,kCFBooleanTrue);[self.layer enqueueSampleBuffer:sample];CFRelease(sample);}CFRelease(f);}CVPixelBufferRelease(b);
}
-(void)pictureInPictureController:(AVPictureInPictureController*)c setPlaying:(BOOL)playing {if(self.layer.controlTimebase)CMTimebaseSetRate(self.layer.controlTimebase,playing?1.0:0.0);[c invalidatePlaybackState];}
-(CMTimeRange)pictureInPictureControllerTimeRangeForPlayback:(AVPictureInPictureController*)c {return CMTimeRangeMake(kCMTimeNegativeInfinity,kCMTimePositiveInfinity);}
-(BOOL)pictureInPictureControllerIsPlaybackPaused:(AVPictureInPictureController*)c {return self.layer.controlTimebase&&CMTimebaseGetRate(self.layer.controlTimebase)==0;}
-(void)pictureInPictureController:(AVPictureInPictureController*)c didTransitionToRenderSize:(CMVideoDimensions)size {}
-(void)pictureInPictureController:(AVPictureInPictureController*)c skipByInterval:(CMTime)interval completionHandler:(void (^)(void))completion {completion();}
-(void)background {  }
-(void)pictureInPictureController:(AVPictureInPictureController*)c failedToStartPictureInPictureWithError:(NSError*)error { NSLog(@"WeChatPiP: %@",error);[self toast:[NSString stringWithFormat:@"%@ (%ld): %@",error.domain,(long)error.code,error.localizedDescription]]; [NSUserDefaults.standardUserDefaults setObject:[NSString stringWithFormat:@"%@ (%ld): %@",error.domain,(long)error.code,error.localizedDescription] forKey:@"WeChatPiP.lastError"]; }
-(void)active { NSString*e=[NSUserDefaults.standardUserDefaults stringForKey:@"WeChatPiP.lastError"];if(e){[self toast:e];[NSUserDefaults.standardUserDefaults removeObjectForKey:@"WeChatPiP.lastError"];} [self scan];[self prepare]; }
-(void)pictureInPictureController:(AVPictureInPictureController*)c restoreUserInterfaceForPictureInPictureStopWithCompletionHandler:(void(^)(BOOL))completion {completion([self window]!=nil);}
@end
__attribute__((constructor)) static void initWCP(void){dispatch_async(dispatch_get_main_queue(),^{static WCP*p;p=[WCP new];[NSNotificationCenter.defaultCenter addObserver:p selector:@selector(active) name:UIApplicationDidBecomeActiveNotification object:nil];[NSNotificationCenter.defaultCenter addObserver:p selector:@selector(background) name:UIApplicationDidEnterBackgroundNotification object:nil];[NSTimer scheduledTimerWithTimeInterval:2 repeats:YES block:^(NSTimer*t){if(UIApplication.sharedApplication.applicationState==UIApplicationStateActive)[p scan];}];[p active];});}
