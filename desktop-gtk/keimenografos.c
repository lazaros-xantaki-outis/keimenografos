/* Κειμενογράφος — C11 και GTK 4.8 ή νεότερο. */

#include <gtk/gtk.h>
#include <string.h>

typedef struct {
    GtkWindow *window;
    GtkTextBuffer *buffer;
    GtkPicture *picture;
    GtkLabel *status;
    GtkNativeDialog *chooser;
    GFile *document;
    gboolean discard_confirmed;
} Editor;

static void show_error(Editor *editor, const char *message)
{
    gtk_label_set_text(editor->status, message);
}

static gboolean load_picture(Editor *editor, GFile *file, GError **error)
{
    GdkTexture *texture = gdk_texture_new_from_file(file, error);

    if (texture == NULL)
        return FALSE;

    gtk_picture_set_paintable(editor->picture, GDK_PAINTABLE(texture));
    g_object_unref(texture);
    return TRUE;
}

static void open_document(Editor *editor, GFile *file)
{
    g_autofree char *content = NULL;
    g_autoptr(GError) error = NULL;
    gsize length = 0;

    if (!g_file_load_contents(file, NULL, &content, &length, NULL, &error)) {
        show_error(editor, error->message);
        return;
    }

    if (length > G_MAXINT) {
        show_error(editor, "Το αρχείο είναι πολύ μεγάλο.");
        return;
    }

    if (!g_utf8_validate(content, (gssize) length, NULL)) {
        show_error(editor, "Το αρχείο πρέπει να είναι κείμενο UTF-8.");
        return;
    }

    gtk_text_buffer_set_text(editor->buffer, content, (int) length);
    GtkTextIter start;
    gtk_text_buffer_get_start_iter(editor->buffer, &start);
    gtk_text_buffer_place_cursor(editor->buffer, &start);
    gtk_text_buffer_set_modified(editor->buffer, FALSE);
    g_set_object(&editor->document, file);
    gtk_label_set_text(editor->status, "Το αρχείο άνοιξε.");
}

static void save_document(Editor *editor, GFile *file)
{
    GtkTextIter start, end;
    gtk_text_buffer_get_bounds(editor->buffer, &start, &end);
    g_autofree char *content = gtk_text_buffer_get_text(editor->buffer, &start, &end, FALSE);
    g_autoptr(GError) error = NULL;

    if (!g_file_replace_contents(file, content, strlen(content), NULL, FALSE,
                                 G_FILE_CREATE_NONE, NULL, NULL, &error)) {
        show_error(editor, error->message);
        return;
    }

    g_set_object(&editor->document, file);
    gtk_text_buffer_set_modified(editor->buffer, FALSE);
    gtk_label_set_text(editor->status, "Το κείμενο αποθηκεύτηκε.");
}

typedef enum { OPEN_TEXT, SAVE_TEXT, CHOOSE_PICTURE } FileAction;

static void file_selected(GtkNativeDialog *dialog, int response, gpointer data)
{
    Editor *editor = data;

    if (response == GTK_RESPONSE_ACCEPT) {
        g_autoptr(GFile) file = gtk_file_chooser_get_file(GTK_FILE_CHOOSER(dialog));
        FileAction action = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(dialog), "file-action"));
        g_autoptr(GError) error = NULL;

        if (file != NULL) {
            switch (action) {
            case OPEN_TEXT:
                open_document(editor, file);
                break;
            case SAVE_TEXT:
                save_document(editor, file);
                break;
            case CHOOSE_PICTURE:
                if (load_picture(editor, file, &error))
                    gtk_label_set_text(editor->status, "Η φωτογραφία άλλαξε.");
                else
                    show_error(editor, error->message);
                break;
            }
        }
    }

    editor->chooser = NULL;
    gtk_native_dialog_destroy(dialog);
    g_object_unref(dialog);
}

static void choose_file(Editor *editor, FileAction action)
{
    if (editor->chooser != NULL)
        return;

    const char *title = "Άνοιγμα κειμένου";
    if (action == SAVE_TEXT)
        title = "Αποθήκευση ως";
    if (action == CHOOSE_PICTURE)
        title = "Επιλογή φωτογραφίας";

    GtkFileChooserNative *chooser = gtk_file_chooser_native_new(
        title, editor->window,
        action == SAVE_TEXT ? GTK_FILE_CHOOSER_ACTION_SAVE : GTK_FILE_CHOOSER_ACTION_OPEN,
        action == SAVE_TEXT ? "Αποθήκευση" : "Επιλογή", "Ακύρωση");

    if (action == SAVE_TEXT) {
        gtk_file_chooser_set_current_name(GTK_FILE_CHOOSER(chooser), "Κείμενο.txt");
    } else if (action == CHOOSE_PICTURE) {
        GtkFileFilter *filter = gtk_file_filter_new();
        gtk_file_filter_set_name(filter, "Εικόνες");
        gtk_file_filter_add_pixbuf_formats(filter);
        gtk_file_chooser_add_filter(GTK_FILE_CHOOSER(chooser), filter);
        g_object_unref(filter);
    }

    editor->chooser = GTK_NATIVE_DIALOG(chooser);
    gtk_native_dialog_set_modal(editor->chooser, TRUE);
    g_object_set_data(G_OBJECT(chooser), "file-action", GINT_TO_POINTER(action));
    g_signal_connect(chooser, "response", G_CALLBACK(file_selected), editor);
    gtk_native_dialog_show(editor->chooser);
}

static void discard_response(GtkDialog *dialog, int response, gpointer data)
{
    Editor *editor = data;
    gboolean closing = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(dialog), "closing"));
    gtk_window_destroy(GTK_WINDOW(dialog));

    if (response != GTK_RESPONSE_ACCEPT)
        return;

    if (closing) {
        editor->discard_confirmed = TRUE;
        gtk_window_close(editor->window);
    } else {
        choose_file(editor, OPEN_TEXT);
    }
}

static void confirm_discard(Editor *editor, gboolean closing)
{
    GtkWidget *dialog = gtk_message_dialog_new(
        editor->window, GTK_DIALOG_MODAL | GTK_DIALOG_DESTROY_WITH_PARENT,
        GTK_MESSAGE_WARNING, GTK_BUTTONS_NONE, "%s", "Υπάρχουν μη αποθηκευμένες αλλαγές.");
    gtk_dialog_add_buttons(GTK_DIALOG(dialog), "Ακύρωση", GTK_RESPONSE_CANCEL,
                           "Απόρριψη αλλαγών", GTK_RESPONSE_ACCEPT, NULL);
    gtk_dialog_set_default_response(GTK_DIALOG(dialog), GTK_RESPONSE_CANCEL);
    g_object_set_data(G_OBJECT(dialog), "closing", GINT_TO_POINTER(closing));
    g_signal_connect(dialog, "response", G_CALLBACK(discard_response), editor);
    gtk_window_present(GTK_WINDOW(dialog));
}

static gboolean close_requested(GtkWindow *window, gpointer data)
{
    (void) window;
    Editor *editor = data;

    if (!editor->discard_confirmed && gtk_text_buffer_get_modified(editor->buffer)) {
        confirm_discard(editor, TRUE);
        return TRUE;
    }

    return FALSE;
}

static void activate_action(GSimpleAction *action, GVariant *parameter, gpointer data)
{
    (void) parameter;
    Editor *editor = data;
    const char *name = g_action_get_name(G_ACTION(action));

    if (g_str_equal(name, "open")) {
        if (gtk_text_buffer_get_modified(editor->buffer))
            confirm_discard(editor, FALSE);
        else
            choose_file(editor, OPEN_TEXT);
    } else if (g_str_equal(name, "save")) {
        if (editor->document != NULL)
            save_document(editor, editor->document);
        else
            choose_file(editor, SAVE_TEXT);
    } else if (g_str_equal(name, "save-as")) {
        choose_file(editor, SAVE_TEXT);
    } else {
        choose_file(editor, CHOOSE_PICTURE);
    }
}

static GtkWidget *action_button(const char *label, const char *action)
{
    GtkWidget *button = gtk_button_new_with_label(label);
    gtk_actionable_set_action_name(GTK_ACTIONABLE(button), action);
    return button;
}

static void free_editor(gpointer data)
{
    Editor *editor = data;
    if (editor->chooser != NULL) {
        gtk_native_dialog_destroy(editor->chooser);
        g_object_unref(editor->chooser);
    }
    g_clear_object(&editor->document);
    g_free(editor);
}

static void activate(GtkApplication *application, gpointer data)
{
    (void) data;
    GtkWindow *existing = gtk_application_get_active_window(application);
    if (existing != NULL) {
        gtk_window_present(existing);
        return;
    }

    Editor *editor = g_new0(Editor, 1);
    editor->window = GTK_WINDOW(gtk_application_window_new(application));
    g_object_set_data_full(G_OBJECT(editor->window), "editor", editor, free_editor);
    g_signal_connect(editor->window, "close-request", G_CALLBACK(close_requested), editor);

    gtk_window_set_title(editor->window, "Κειμενογράφος");
    gtk_window_set_default_size(editor->window, 1000, 670);

    static const GActionEntry actions[] = {
        { .name = "open", .activate = activate_action },
        { .name = "save", .activate = activate_action },
        { .name = "save-as", .activate = activate_action },
        { .name = "picture", .activate = activate_action },
    };
    g_action_map_add_action_entries(G_ACTION_MAP(editor->window), actions,
                                    G_N_ELEMENTS(actions), editor);
    gtk_application_set_accels_for_action(application, "win.open",
                                         (const char *[]) { "<Primary>o", NULL });
    gtk_application_set_accels_for_action(application, "win.save",
                                         (const char *[]) { "<Primary>s", NULL });
    gtk_application_set_accels_for_action(application, "win.save-as",
                                         (const char *[]) { "<Primary><Shift>s", NULL });

    GtkHeaderBar *header = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_header_bar_pack_start(header, action_button("Άνοιγμα", "win.open"));
    gtk_header_bar_pack_start(header, action_button("Αποθήκευση", "win.save"));
    gtk_header_bar_pack_start(header, action_button("Αποθήκευση ως", "win.save-as"));
    gtk_header_bar_pack_end(header, action_button("Φωτογραφία", "win.picture"));
    gtk_window_set_titlebar(editor->window, GTK_WIDGET(header));

    GtkWidget *overlay = gtk_overlay_new();
    gtk_widget_add_css_class(overlay, "backdrop");
    editor->picture = GTK_PICTURE(gtk_picture_new());
    gtk_picture_set_content_fit(editor->picture, GTK_CONTENT_FIT_COVER);
    gtk_overlay_set_child(GTK_OVERLAY(overlay), GTK_WIDGET(editor->picture));
    gtk_window_set_child(editor->window, overlay);

    GtkWidget *columns = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_box_set_homogeneous(GTK_BOX(columns), TRUE);
    gtk_overlay_add_overlay(GTK_OVERLAY(overlay), columns);
    gtk_overlay_set_measure_overlay(GTK_OVERLAY(overlay), columns, TRUE);

    GtkWidget *panel = gtk_box_new(GTK_ORIENTATION_VERTICAL, 10);
    gtk_widget_add_css_class(panel, "paper");
    gtk_widget_set_margin_start(panel, 22);
    gtk_widget_set_margin_end(panel, 12);
    gtk_widget_set_margin_top(panel, 22);
    gtk_widget_set_margin_bottom(panel, 22);
    gtk_box_append(GTK_BOX(columns), panel);
    gtk_box_append(GTK_BOX(columns), gtk_box_new(GTK_ORIENTATION_VERTICAL, 0));

    GtkWidget *text = gtk_text_view_new();
    editor->buffer = gtk_text_view_get_buffer(GTK_TEXT_VIEW(text));
    gtk_text_view_set_wrap_mode(GTK_TEXT_VIEW(text), GTK_WRAP_WORD_CHAR);
    gtk_text_view_set_left_margin(GTK_TEXT_VIEW(text), 18);
    gtk_text_view_set_right_margin(GTK_TEXT_VIEW(text), 18);
    gtk_text_view_set_top_margin(GTK_TEXT_VIEW(text), 18);
    gtk_text_view_set_bottom_margin(GTK_TEXT_VIEW(text), 18);
    gtk_text_view_set_pixels_inside_wrap(GTK_TEXT_VIEW(text), 4);
    gtk_accessible_update_property(GTK_ACCESSIBLE(text),
                                   GTK_ACCESSIBLE_PROPERTY_LABEL, "Κείμενο", -1);

    GtkWidget *scroll = gtk_scrolled_window_new();
    gtk_widget_set_vexpand(scroll, TRUE);
    gtk_scrolled_window_set_child(GTK_SCROLLED_WINDOW(scroll), text);
    gtk_box_append(GTK_BOX(panel), scroll);

    editor->status = GTK_LABEL(gtk_label_new(""));
    gtk_label_set_xalign(editor->status, 0.0f);
    gtk_label_set_wrap(editor->status, TRUE);
    gtk_box_append(GTK_BOX(panel), GTK_WIDGET(editor->status));

    GtkCssProvider *style = gtk_css_provider_new();
    gtk_css_provider_load_from_data(style,
        ".backdrop { background-color: #d7e1e3; }"
        ".paper { background-color: rgba(253, 252, 248, 0.82);"
        " border-radius: 16px; padding: 8px; }"
        ".paper textview, .paper textview text { background-color: transparent;"
        " color: #242025; caret-color: #242025; font-size: 17px; }"
        ".paper textview text selection { background-color: #553246; color: white; }"
        ".paper label { color: #493643; padding: 0 10px 6px; }", -1);
    gtk_style_context_add_provider_for_display(gtk_widget_get_display(overlay),
        GTK_STYLE_PROVIDER(style), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);
    g_object_unref(style);

    GdkTexture *photo = gdk_texture_new_from_resource("/org/keimenografos/Editor/background.png");
    gtk_picture_set_paintable(editor->picture, GDK_PAINTABLE(photo));
    g_object_unref(photo);

    gtk_window_present(editor->window);
    gtk_widget_grab_focus(text);
}

int main(int argc, char **argv)
{
    GtkApplication *application = gtk_application_new("org.keimenografos.Editor",
                                                       G_APPLICATION_NON_UNIQUE);
    g_signal_connect(application, "activate", G_CALLBACK(activate), NULL);
    int status = g_application_run(G_APPLICATION(application), argc, argv);
    g_object_unref(application);
    return status;
}
