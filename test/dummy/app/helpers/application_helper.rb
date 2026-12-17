module ApplicationHelper
  include DummyLayoutHelper

  def dummy_page_nav(title:, back_url: nil, back_label: "Home")
    content_for(:title, title) if title.present?
    content_for(:page_nav_back_url, back_url) if back_url.present?
    content_for(:page_nav_back_label, back_label) if back_label.present?

    return unless respond_to?(:flat_pack_page_nav)

    kwargs = { round: true, style: :default }
    kwargs[:back_href] = back_url if back_url.present?
    kwargs[:back_tooltip] = back_label if back_label.present?
    flat_pack_page_nav(**kwargs)
  end

  def dummy_published_page_url(kind)
    RecordingStudioTermsAndConditions::Admin.live_page_url(kind)
  end

  def recording_studio_terms_demo_documents
    RecordingStudioTermsAndConditions::Terms::CLICKWRAP_KINDS.filter_map do |kind|
      RecordingStudioTermsAndConditions.current_published_for(kind: kind)
    end
  end

  def dummy_admin_root_recording
    admin_root = AdminRoot.find_by(name: "Admin")
    RecordingStudio.root_recording_for(admin_root) if admin_root
  end
end
