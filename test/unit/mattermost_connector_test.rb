require File.expand_path('../../test_helper', __FILE__)

class RedmineBridge::MattermostConnectorTest < ActiveSupport::TestCase
  fixtures :projects, :users, :trackers, :issue_statuses, :enumerations, :issues

  def test_issue_is_saved_when_mattermost_confirmation_is_forbidden
    source = Issue.find(1)
    integration = BridgeIntegration.create!(
      name: 'Mattermost', key: 'mattermost-test', connector_id: 'mattermost', project: source.project,
      settings: {
        'statuses' => { 'default' => source.status_id },
        'priorities' => { 'default' => source.priority_id },
        'mattermost_api_url' => 'mattermost.example.test',
        'mattermost_team_id' => 'test-team',
        'mattermost_author_id' => source.author_id,
        'mattermost_default_tracker_id' => source.tracker_id,
        'mattermost_default_status_id' => source.status_id,
        'mattermost_default_priority_id' => source.priority_id
      }
    )
    connector = RedmineBridge::MattermostConnector.new(integration: integration)
    params = { 'channel_id' => 'channel', 'post_id' => 'post', 'root_id' => '', 'text' => '@bot issue: Test issue' }
    RestClient.expects(:post).raises(RestClient::Forbidden.new(nil, 403))

    assert_difference ['Issue.count', 'ExternalIssue.count'], 1 do
      connector.on_webhook_event(params: params, issue_repository: nil, test: false)
    end

    issue = integration.external_issues.find_by!(external_id: '|post').redmine_issue
    assert_equal 'Test issue', issue.subject
  end

  def test_private_notes_are_not_sent_to_mattermost
    connector = RedmineBridge::MattermostConnector.new(integration: stub(settings: {}))
    journal = stub(private_notes?: true)
    external_issue = stub(external_id: 'root|post')

    RedmineBridge::MattermostClient.any_instance.expects(:issue_updated).never

    connector.on_issue_update(journal: journal, external_issue: external_issue)
  end
end
