#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;

  // Pencere kapatma: Dart'a "kaydedilmemiş oyun var mı" diye soruluyor
  // (Windows'taki flutter_window.cpp ile aynı kanal ve aynı kural).
  FlMethodChannel* window_channel;
  GtkWindow* window;
  gboolean close_approved;
  gboolean close_pending;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Ekran kaydı (10.10.0): Dart kaydedilecek pencerenin X11 kimliğini ve
// piksel boyutunu soruyor (bkz. lib/services/screen_recording.dart).
// X11 dışında (Wayland) boş dönüyor; Dart bunu söylüyor.
static void window_method_cb(FlMethodChannel* channel,
                             FlMethodCall* method_call, gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  g_autoptr(FlMethodResponse) response = nullptr;
  if (g_strcmp0(fl_method_call_get_name(method_call), "captureTarget") == 0) {
    GdkWindow* gdk_window =
        self->window == nullptr ? nullptr
                                : gtk_widget_get_window(GTK_WIDGET(self->window));
    if (gdk_window != nullptr && GDK_IS_X11_WINDOW(gdk_window)) {
      const gint scale = gdk_window_get_scale_factor(gdk_window);
      g_autoptr(FlValue) result = fl_value_new_map();
      fl_value_set_string_take(
          result, "xid",
          fl_value_new_int(static_cast<int64_t>(gdk_x11_window_get_xid(gdk_window))));
      fl_value_set_string_take(
          result, "width",
          fl_value_new_int(gdk_window_get_width(gdk_window) * scale));
      fl_value_set_string_take(
          result, "height",
          fl_value_new_int(gdk_window_get_height(gdk_window) * scale));
      GtkWidget* view = gtk_bin_get_child(GTK_BIN(self->window));
      gint x = 0, y = 0;
      if (view != nullptr && gtk_widget_translate_coordinates(
              view, GTK_WIDGET(self->window), 0, 0, &x, &y)) {
        fl_value_set_string_take(result, "viewLeft", fl_value_new_int(x * scale));
        fl_value_set_string_take(result, "viewTop", fl_value_new_int(y * scale));
        fl_value_set_string_take(result, "viewWidth",
            fl_value_new_int(gtk_widget_get_allocated_width(view) * scale));
        fl_value_set_string_take(result, "viewHeight",
            fl_value_new_int(gtk_widget_get_allocated_height(view) * scale));
      }
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(result));
    } else {
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    }
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }
  fl_method_call_respond(method_call, response, nullptr);
}

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Dart'ın kapatma cevabı. Yalnızca açık bir "false" pencereyi açık tutar;
// cevap yoksa ya da hata varsa kapatılıyor: kullanıcı pencerede
// hapsolmasın.
static void request_close_cb(GObject* object, GAsyncResult* result,
                             gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  self->close_pending = FALSE;

  gboolean allow = TRUE;
  g_autoptr(GError) error = nullptr;
  g_autoptr(FlMethodResponse) response = fl_method_channel_invoke_method_finish(
      FL_METHOD_CHANNEL(object), result, &error);
  if (response != nullptr && FL_IS_METHOD_SUCCESS_RESPONSE(response)) {
    FlValue* value = fl_method_success_response_get_result(
        FL_METHOD_SUCCESS_RESPONSE(response));
    if (value != nullptr && fl_value_get_type(value) == FL_VALUE_TYPE_BOOL &&
        !fl_value_get_bool(value)) {
      allow = FALSE;
    }
  }

  if (allow && self->window != nullptr) {
    self->close_approved = TRUE;
    gtk_window_close(self->window);
  }
}

// Pencerenin kapatma düğmesi. Onay yoksa Dart'a sorulup bekleniyor.
static gboolean delete_event_cb(GtkWidget* widget, GdkEvent* event,
                                gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (self->close_approved || self->window_channel == nullptr) {
    return FALSE;
  }
  // Pencere simge durumundaysa soru görünmez; öne getir.
  gtk_window_present(GTK_WINDOW(widget));
  if (!self->close_pending) {
    self->close_pending = TRUE;
    fl_method_channel_invoke_method(self->window_channel, "requestClose",
                                    nullptr, nullptr, request_close_cb, self);
  }
  return TRUE;
}

// Sistemin yazı ölçeği (Cinnamon/GNOME "text-scaling-factor").
//
// GTK bunu Xft DPI olarak taşıyor: 96 × ölçek × 1024 (1,2 → 115 DPI).
// Uygulama tarafında aynı ölçek Flutter'dan okunuyor (Layout.uiZoom) ve
// aynı sınırlarla (1–2) kırpılıyor.
static double ui_zoom() {
  GtkSettings* settings = gtk_settings_get_default();
  if (settings == nullptr) {
    return 1.0;
  }
  gint xft_dpi = 0;
  g_object_get(settings, "gtk-xft-dpi", &xft_dpi, nullptr);
  if (xft_dpi <= 0) {
    return 1.0;
  }
  return CLAMP(xft_dpi / 1024.0 / 96.0, 1.0, 2.0);
}

// Pencere simgesi: yürütülebilir dosyanın yanındaki data/ klasöründen.
static void set_window_icon(GtkWindow* window) {
  g_autofree gchar* exe = g_file_read_link("/proc/self/exe", nullptr);
  if (exe == nullptr) {
    return;
  }
  g_autofree gchar* dir = g_path_get_dirname(exe);
  g_autofree gchar* icon =
      g_build_filename(dir, "data", "chess_library.png", nullptr);
  if (g_file_test(icon, G_FILE_TEST_EXISTS)) {
    gtk_window_set_icon_from_file(window, icon, nullptr);
  }
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  // Tek pencere: uygulama açıkken yeniden başlatılırsa açık pencere öne
  // geliyor (Windows'taki gibi). İki kopya aynı veri dosyalarına yazıp
  // birbirinin değişikliğini ezebilirdi.
  if (self->window != nullptr) {
    gtk_window_present(self->window);
    return;
  }
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  self->window = window;

  // Use a header bar when running in GNOME as this is the common style used
  // by applications and is the setup most users will be using (e.g. Ubuntu
  // desktop).
  // If running on X and not using GNOME then just use a traditional title bar
  // in case the window manager does more exotic layout, e.g. tiling.
  // If running on Wayland assume the header bar will work (may need changing
  // if future cases occur).
  gboolean use_header_bar = TRUE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_widget_show(GTK_WIDGET(header_bar));
    gtk_header_bar_set_title(header_bar, "Chess Library");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, "Chess Library");
  }

  // Windows sürümüyle aynı açılış boyutu, arayüzle aynı oranda büyümüş.
  //
  // Uygulama Linux'ta bütün arayüzü sistemin ölçeği kadar büyütüyor
  // (lib/widgets/responsive.dart, DesktopScale). Pencere 1180x820 piksel
  // kalsaydı 1,2 ölçekte içeride 983 birim kalır, iki sütunlu yerleşim
  // (1100) telefon düzenine düşerdi. Windows'ta aynı sayılar zaten
  // mantıksal birim.
  const double zoom = ui_zoom();
  gtk_window_set_default_size(window, static_cast<int>(1180 * zoom),
                              static_cast<int>(820 * zoom));
  // Windows'taki gibi büyütülmüş açılıyor (win32_window.cpp,
  // SW_SHOWMAXIMIZED): tahta ve yan panel birlikte rahat sığsın. Tam ekran
  // değil; başlık çubuğu kalıyor, küçültülünce yukarıdaki boyuta dönüyor.
  // 10.5.0'da Linux'a taşınırken unutulmuştu.
  gtk_window_maximize(window);
  set_window_icon(window);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);
  // Impeller kapalı, Skia çiziyor (Windows'taki gibi).
  //
  // Flutter 3.47'de Linux'ta varsayılan Impeller'ın OpenGL arka ucu
  // ("OpenGLESSDF") şekilleri kenar yumuşatmasız çiziyordu: SVG taşların
  // kenarları piksel piksel basamaklı, arada ara ton yok (yazılar
  // düzgündü). Gerçek bir Linux Mint masaüstünde görüldü (10.6.0); CI'nin
  // sanal ekranında tahta yoktu. Skia aynı kütüphanede geliyor.
  fl_dart_project_set_enable_impeller(project, FALSE);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  // Kapatma isteği Dart'a soruluyor (bkz. lib/main.dart, _onWindowCall).
  FlEngine* engine = fl_view_get_engine(view);
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->window_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(engine), "chess_library/window",
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->window_channel,
                                            window_method_cb, self, nullptr);
  g_signal_connect(window, "delete-event", G_CALLBACK(delete_event_cb), self);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_object(&self->window_channel);
  self->window = nullptr;
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {
  self->window_channel = nullptr;
  self->window = nullptr;
  self->close_approved = FALSE;
  self->close_pending = FALSE;
}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  // Bayrak yok (0): uygulama tekil, ikinci başlatma ilkini öne getirir.
  // G_APPLICATION_DEFAULT_FLAGS eski GLib'de yok, G_APPLICATION_FLAGS_NONE
  // yenisinde "kullanımdan kalktı" uyarısı veriyor (-Werror ile hata).
  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     (GApplicationFlags)0, nullptr));
}
