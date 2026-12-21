# Synthetic input for check.rb. Prism reads this file without loading Rails.
class BadgeComponent < ViewComponent::Base
  renders_one :icon

  def initialize(label: nil, tone: nil, compact: false)
    @props = { label: label, tone: tone, compact: compact }
  end

  def call
    render_vue("ui-badge", @props)
  end
end
