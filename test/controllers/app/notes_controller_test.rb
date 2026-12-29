require "test_helper"

class App::NotesControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    @user = users(:joel)
    @blog = blogs(:joel)
    @user.update!(features: [ "notes" ])
    @blog.update!(notes_enabled: true)
    login_as @user
  end

  test "lists notes and offers to edit only recent ones" do
    get app_notes_path

    assert_response :success
    assert_select "nav a[aria-current=page]", text: /Note/
    assert_select "form textarea[name='note[text]']"
    assert_select "a[href=?]", edit_app_note_path(notes(:latest))
    assert_select "a[href=?]", edit_app_note_path(notes(:older)), count: 0
  end

  test "explains how to show notes on the blog" do
    get app_notes_path
    assert_select "dialog", text: /{{ notes }}/
    assert_select "dialog a[href$='/notes.rss']"

    @blog.notes.destroy_all
    get app_notes_path
    assert_select "code", text: "{{ notes }}"
  end

  test "links web addresses for subscribers only" do
    @blog.update!(external_links_in_new_tab: true)
    @blog.notes.create!(text: %(<b>Bold</b> https://example.com/"onmouseover="alert(1)))

    get app_notes_path
    assert_select "p a[target=_blank][rel=noopener][href=?]", "https://example.com/tides?a=1&b=2", text: "https://example.com/tides?a=1&b=2"
    assert_select "p b, p [onmouseover]", count: 0

    @user.subscription.destroy!

    get app_notes_path
    assert_select "p", text: %r{https://example\.com/tides}
    assert_select "p a[href^='https://example.com']", count: 0
  end

  test "posts a note" do
    assert_difference -> { @blog.notes.count }, 1 do
      post app_notes_path, params: { note: { text: "Hello" } }
    end

    assert_redirected_to app_notes_path
  end

  test "keeps what was written when it is too long" do
    text = "a" * 141

    assert_no_difference -> { Note.count } do
      post app_notes_path, params: { note: { text: text } }
    end

    assert_response :unprocessable_entity
    assert_select "textarea", text: text
    assert_select ".field-error", text: /too long/
  end

  test "edits a recent note" do
    get edit_app_note_path(notes(:latest))
    assert_select "turbo-frame textarea", text: /eating chips/

    patch app_note_path(notes(:latest)), params: { note: { text: "Changed" } }
    assert_redirected_to app_notes_path
    assert_equal "Changed", notes(:latest).reload.text
  end

  test "refuses to edit an old note" do
    patch app_note_path(notes(:older)), params: { note: { text: "Changed" } }

    assert_response :unprocessable_entity
    assert_select ".field-error", text: /only be edited for an hour/
  end

  test "deletes a note" do
    assert_difference -> { @blog.notes.count }, -1 do
      delete app_note_path(notes(:older))
    end
  end

  test "can't touch another blog's note" do
    note = blogs(:vivian).notes.create!(text: "Mine")

    delete app_note_path(note)

    assert_response :not_found
    assert Note.exists?(note.id)
  end

  test "can be tidied but not added to while notes are off" do
    @blog.update!(notes_enabled: false)

    get app_notes_path
    assert_response :success
    assert_select "nav a[href=?]", app_notes_path, count: 0
    assert_select "textarea", count: 0
    assert_select "turbo-frame p", text: "Taking the coast road home"
    assert_select "a[href*=?]", "/notes/#{notes(:older).token}", count: 0

    assert_no_difference -> { @blog.notes.count } do
      post app_notes_path, params: { note: { text: "Not yet" } }
    end
    assert_redirected_to app_notes_path

    assert_difference -> { @blog.notes.count }, -1 do
      delete app_note_path(notes(:older))
    end
  end

  test "is out of reach without the feature" do
    @user.update!(features: [])

    get app_notes_path
    assert_redirected_to app_root_path
  end
end
