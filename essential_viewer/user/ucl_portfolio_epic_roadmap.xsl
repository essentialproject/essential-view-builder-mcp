<?xml version="1.0" encoding="UTF-8"?>
<!-- Portfolio Epic Roadmap: a project-focused version of ucl_programme_roadmap.xsl.
     One tab per portfolio (Group_Actor), listing that portfolio's Portfolio Epics (Projects) on the term timeline.
     Epics can be grouped by Delivery Initiative (Programme), with epics that have none at the bottom,
     and sorted by start date, end date or status. The details pane drills between epics and initiatives. -->
<xsl:stylesheet version="2.0" xpath-default-namespace="http://protege.stanford.edu/xml" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:pro="http://protege.stanford.edu/xml" xmlns:eas="http://www.enterprise-architecture.org/essential" xmlns:xs="http://www.w3.org/2001/XMLSchema">
    <xsl:output method="html" omit-xml-declaration="yes" indent="yes"/>

    <!-- ===== Model variables ===== -->
    <!-- Anything whose lifecycle status is "Archived" is left out (programmes and epics alike). -->
    <xsl:variable name="allInstances" select="/node()/simple_instance"/>
    <xsl:variable name="archivedStatuses" select="$allInstances[own_slot_value[slot_reference=('enumeration_value','name')]/value[lower-case(normalize-space(.)) = 'archived']]"/>
    <xsl:variable name="allProgrammes" select="/node()/simple_instance[type='Programme'][not(own_slot_value[slot_reference='project_lifecycle_status']/value = $archivedStatuses/name)]"/>
    <xsl:variable name="allProjects" select="/node()/simple_instance[type='Project'][not(own_slot_value[slot_reference='project_lifecycle_status']/value = $archivedStatuses/name)]"/>
    <xsl:variable name="allPMs" select="/node()/simple_instance[type='Business_Performance_Measure']"/>
    <xsl:variable name="allPMCats" select="/node()/simple_instance[type='Performance_Measure_Category']"/>
    <xsl:variable name="allSQV" select="/node()/simple_instance[supertype='Service_Quality_Value' or type='Business_Service_Quality_Value']"/>
    <xsl:variable name="allA2R" select="/node()/simple_instance[type='ACTOR_TO_ROLE_RELATION']"/>
    <xsl:variable name="allActors" select="/node()/simple_instance[type=('Group_Actor','Individual_Actor')]"/>
    <xsl:variable name="allRoadmaps" select="/node()/simple_instance[type='Roadmap']"/>
    <xsl:variable name="allExtLinks" select="/node()/simple_instance[type='External_Reference_Link']"/>
    <xsl:variable name="allStrategicPlans" select="/node()/simple_instance[type='Enterprise_Strategic_Plan']"/>
    <xsl:key name="instByName" match="/node()/simple_instance" use="name"/>

    <!-- Business roles whose name marks the portfolio lead ('Lead Portfolio', formerly 'Programme Manager') -->
    <xsl:variable name="allBusRoles" select="/node()/simple_instance[type=('Group_Business_Role','Individual_Business_Role')]"/>
    <xsl:variable name="portfolioRoles" select="$allBusRoles[own_slot_value[slot_reference='name']/value=('Lead Portfolio','Programme Manager')]"/>

    <!-- JSON-safe text escaper -->
    <xsl:function name="eas:jsonText">
        <xsl:param name="theString"/>
        <xsl:variable name="s1" select="replace(string($theString), '\\', '\\\\')"/>
        <xsl:variable name="s2" select="replace($s1, '&quot;', '\\&quot;')"/>
        <xsl:variable name="s3" select="replace($s2, '&#10;', ' ')"/>
        <xsl:variable name="s4" select="replace($s3, '&#13;', ' ')"/>
        <xsl:variable name="s5" select="replace($s4, '&#9;', ' ')"/>
        <xsl:value-of select="$s5"/>
    </xsl:function>

    <!-- Performance-measure label for an element in a category (e.g. 'Change Classification', 'RAG') -->
    <xsl:function name="eas:pmValue">
        <xsl:param name="elem"/>
        <xsl:param name="catName"/>
        <xsl:variable name="cat" select="$allPMCats[own_slot_value[slot_reference='name']/value=$catName]"/>
        <xsl:variable name="pms" select="$allPMs[own_slot_value[slot_reference='pm_measured_element']/value = $elem/name][own_slot_value[slot_reference='pm_category']/value = $cat/name]"/>
        <xsl:variable name="val" select="$allSQV[name = $pms[1]/own_slot_value[slot_reference='pm_performance_value']/value]"/>
        <xsl:variable name="label" select="string($val[1]/own_slot_value[slot_reference='service_quality_value_value']/value)"/>
        <xsl:choose>
            <xsl:when test="normalize-space($label) != ''"><xsl:value-of select="$label"/></xsl:when>
            <xsl:otherwise><xsl:value-of select="replace(string($val[1]/own_slot_value[slot_reference='name']/value), '^.* - ', '')"/></xsl:otherwise>
        </xsl:choose>
    </xsl:function>

    <!-- All performance-measure labels for an element in a category (e.g. 'Jira Component') -->
    <xsl:function name="eas:pmValues" as="xs:string*">
        <xsl:param name="elem"/>
        <xsl:param name="catName"/>
        <xsl:variable name="cat" select="$allPMCats[own_slot_value[slot_reference='name']/value=$catName]"/>
        <xsl:variable name="pms" select="$allPMs[own_slot_value[slot_reference='pm_measured_element']/value = $elem/name][own_slot_value[slot_reference='pm_category']/value = $cat/name]"/>
        <xsl:for-each select="$pms">
            <xsl:variable name="val" select="$allSQV[name = current()/own_slot_value[slot_reference='pm_performance_value']/value]"/>
            <xsl:variable name="label" select="string($val[1]/own_slot_value[slot_reference='service_quality_value_value']/value)"/>
            <xsl:choose>
                <xsl:when test="normalize-space($label) != ''"><xsl:sequence select="$label"/></xsl:when>
                <xsl:otherwise><xsl:sequence select="replace(string($val[1]/own_slot_value[slot_reference='name']/value), '^.* - ', '')"/></xsl:otherwise>
            </xsl:choose>
        </xsl:for-each>
    </xsl:function>

    <!-- Portfolio (actor name) for an element, from its 'Lead Portfolio' stakeholder relation -->
    <xsl:function name="eas:portfolio">
        <xsl:param name="elem"/>
        <xsl:variable name="rels" select="$allA2R[name = $elem/own_slot_value[slot_reference='stakeholders']/value]"/>
        <xsl:variable name="leadRole" select="$portfolioRoles[own_slot_value[slot_reference='name']/value='Lead Portfolio']"/>
        <xsl:variable name="byLeadRole" select="$rels[own_slot_value[slot_reference='act_to_role_to_role']/value = $leadRole/name]"/>
        <xsl:variable name="byLeadName" select="$rels[ends-with(own_slot_value[slot_reference='relation_name']/value, 'as Lead Portfolio')]"/>
        <xsl:variable name="byAnyRole" select="$rels[own_slot_value[slot_reference='act_to_role_to_role']/value = $portfolioRoles/name]"/>
        <xsl:variable name="byOldName" select="$rels[ends-with(own_slot_value[slot_reference='relation_name']/value, 'as Programme Manager')]"/>
        <xsl:variable name="pmRel" select="($byLeadRole, $byLeadName, $byAnyRole, $byOldName)[1]"/>
        <xsl:variable name="actor" select="$allActors[name = $pmRel/own_slot_value[slot_reference='act_to_role_from_actor']/value]"/>
        <xsl:value-of select="string($actor[1]/own_slot_value[slot_reference='name']/value)"/>
    </xsl:function>

    <!-- Fallback portfolio for an element with no 'Lead Portfolio' relation: any stakeholder actor
         (linked either way round) that is a "(Portfolio)" group, or sits up to two levels under one. -->
    <xsl:function name="eas:stakeholderPortfolio">
        <xsl:param name="elem"/>
        <xsl:variable name="rels" select="$allA2R[name = $elem/own_slot_value[slot_reference='stakeholders']/value] | $allA2R[own_slot_value[slot_reference='stakeholder_of_elements']/value = $elem/name]"/>
        <xsl:variable name="a1" select="$allActors[name = $rels/own_slot_value[slot_reference='act_to_role_from_actor']/value]"/>
        <xsl:variable name="a2" select="$allActors[name = $a1/own_slot_value[slot_reference='is_member_of_actor']/value]"/>
        <xsl:variable name="a3" select="$allActors[name = $a2/own_slot_value[slot_reference='is_member_of_actor']/value]"/>
        <xsl:variable name="pf" select="($a1[contains(string(own_slot_value[slot_reference='name']/value[1]),'(Portfolio)')], $a2[contains(string(own_slot_value[slot_reference='name']/value[1]),'(Portfolio)')], $a3[contains(string(own_slot_value[slot_reference='name']/value[1]),'(Portfolio)')])[1]"/>
        <xsl:value-of select="string($pf/own_slot_value[slot_reference='name']/value[1])"/>
    </xsl:function>

    <!-- Readable label of the lifecycle status an element points at -->
    <xsl:function name="eas:statusLabel">
        <xsl:param name="elem"/>
        <xsl:variable name="st" select="key('instByName', $elem/own_slot_value[slot_reference='project_lifecycle_status']/value, root($elem))[1]"/>
        <xsl:variable name="ev" select="string($st/own_slot_value[slot_reference='enumeration_value']/value[1])"/>
        <xsl:value-of select="if (normalize-space($ev) != '') then $ev else string($st/own_slot_value[slot_reference='name']/value[1])"/>
    </xsl:function>

    <!-- Update link: first external reference link on the element that has a URL -->
    <xsl:function name="eas:updateUrl">
        <xsl:param name="elem"/>
        <xsl:value-of select="string(($allExtLinks[name = $elem/own_slot_value[slot_reference='external_reference_links']/value]/own_slot_value[slot_reference='external_reference_url']/value[normalize-space(.)!=''])[1])"/>
    </xsl:function>

    <xsl:template match="/">
        <html>
            <head>
                <meta charset="UTF-8"/>
                <title>UCL Portfolio Epic Roadmap</title>
                <style>
                    @import url('https://fonts.googleapis.com/css2?family=DM+Sans:ital,opsz,wght@0,9..40,100..1000;1,9..40,100..1000&amp;display=swap');
                    :root{--p800:#361A54;--p700:#4A1B94;--p600:#6023C0;--p400:#993AFF;--p200:#DDBDFF;--p50:#F5F0FF;--g50:#F9FAFB;--g100:#F3F4F6;--g200:#E5E7EB;--g500:#6B7280;--g600:#4B5563;--g900:#111827;--success:#1AAB40;--warning:#F59E0B;--error:#DC2626;}
                    *{margin:0;padding:0;box-sizing:border-box;}
                    body{font-family:'DM Sans',sans-serif;background:#F9FAFB;color:var(--g900);padding:24px;}
                    .roadmap-container{max-width:1780px;margin:0 auto;}
                    .roadmap-header{display:flex;justify-content:space-between;align-items:center;margin-bottom:20px;}
                    .roadmap-header h1{font-size:1.5rem;font-weight:700;color:var(--p800);}
                    .roadmap-header .meta{font-size:0.8rem;color:var(--g500);}
                    /* controls */
                    .controls{display:flex;align-items:center;flex-wrap:wrap;gap:22px;margin-bottom:16px;}
                    .ctl-title{font-size:0.85rem;font-weight:700;color:var(--p800);}
                    .name-filter{padding:7px 12px;border:1px solid var(--p200);border-radius:8px;font-family:'DM Sans',sans-serif;font-size:0.85rem;min-width:280px;color:var(--g900);background:#fff;}
                    .name-filter:focus{outline:2px solid var(--p400);outline-offset:1px;border-color:var(--p400);}
                    .filter-count{font-size:0.8rem;color:var(--g500);}
                    .controls select{padding:6px 10px;border:1px solid var(--p200);border-radius:8px;font-family:'DM Sans',sans-serif;font-size:0.85rem;background:#fff;color:var(--p800);}
                    .switch-wrap{display:inline-flex;align-items:center;gap:8px;cursor:pointer;user-select:none;position:relative;}
                    .switch-wrap input{position:absolute;opacity:0;width:0;height:0;}
                    .switch{position:relative;width:38px;height:22px;background:var(--g200);border-radius:22px;transition:background 0.2s;flex-shrink:0;}
                    .switch::after{content:'';position:absolute;top:3px;left:3px;width:16px;height:16px;background:#fff;border-radius:50%;transition:transform 0.2s;box-shadow:0 1px 3px rgba(0,0,0,0.3);}
                    .switch-wrap input:checked + .switch{background:var(--p600);}
                    .switch-wrap input:checked + .switch::after{transform:translateX(16px);}
                    .switch-wrap input:focus-visible + .switch{outline:2px solid var(--p400);outline-offset:2px;}
                    .switch-label{font-size:0.85rem;font-weight:600;color:var(--p800);}
                    /* portfolio tabs */
                    .portfolio-nav{display:flex;gap:8px;flex-wrap:wrap;margin-bottom:20px;border-bottom:2px solid var(--g200);}
                    .portfolio-nav a{padding:8px 16px;font-size:0.82rem;font-weight:600;color:var(--g600);text-decoration:none;border-bottom:3px solid transparent;cursor:pointer;}
                    .portfolio-nav a:hover{color:var(--p600);}
                    .portfolio-nav a.active{color:var(--p800);border-bottom-color:var(--p600);}
                    .portfolio-nav .tab-count{font-weight:500;color:var(--g500);margin-left:4px;}
                    /* term grid */
                    .term-header{display:grid;grid-template-columns:560px repeat(8,1fr);border-bottom:2px solid var(--g200);}
                    .term-header .label-col{padding:8px;font-size:0.75rem;color:var(--g500);font-weight:700;}
                    .term-cell{text-align:center;padding:10px 4px;font-size:0.78rem;font-weight:600;color:#fff;background:var(--p800);border-left:1px solid var(--p700);}
                    /* epic row */
                    .epic-row{display:grid;grid-template-columns:560px 1fr;min-height:44px;border-bottom:1px solid var(--g200);cursor:pointer;}
                    .epic-row:hover{background:var(--g50);}
                    .epic-label{padding:8px 12px 8px 8px;display:flex;align-items:center;gap:8px;font-size:0.8rem;font-weight:600;color:var(--g900);}
                    .epic-ref{flex-shrink:0;width:70px;font-weight:700;color:var(--p600);}
                    .epic-name{flex:1;line-height:1.3;}
                    .epic-di{display:block;font-size:0.72rem;font-weight:600;color:var(--p600);cursor:pointer;margin-top:2px;}
                    .epic-di:hover{text-decoration:underline;color:var(--p800);}
                    .status-pill{flex-shrink:0;font-size:0.66rem;font-weight:700;padding:2px 9px;border-radius:10px;color:#fff;white-space:nowrap;}
                    .rag{width:12px;height:12px;border-radius:50%;flex-shrink:0;}
                    .rag-red{background:var(--error);}
                    .rag-amber{background:var(--warning);}
                    .rag-green{background:var(--success);}
                    .timeline-area{position:relative;padding:10px 0;}
                    .grid-lines{position:absolute;top:0;left:0;right:0;bottom:0;display:grid;grid-template-columns:repeat(8,1fr);pointer-events:none;}
                    .grid-line{border-left:1px solid var(--g200);}
                    .epic-bar{position:absolute;height:20px;border-radius:4px;top:50%;transform:translateY(-50%);opacity:0.9;}
                    .epic-row:hover .epic-bar{opacity:1;}
                    .due-marker{position:absolute;top:50%;width:11px;height:11px;background:#fff;border:2px solid var(--p800);transform:translate(-50%,-50%) rotate(45deg);z-index:5;}
                    .no-dates{position:absolute;left:8px;top:50%;transform:translateY(-50%);font-size:0.72rem;color:var(--g500);font-style:italic;}
                    .pre-start{position:absolute;left:0;top:50%;transform:translateY(-50%);z-index:6;}
                    .pre-start-badge{display:inline-block;background:var(--p400);color:#fff;font-size:0.62rem;font-weight:700;padding:0 12px 0 7px;height:22px;line-height:22px;white-space:nowrap;clip-path:polygon(0 0,calc(100% - 9px) 0,100% 50%,calc(100% - 9px) 100%,0 100%);border-radius:4px 0 0 4px;}
                    /* delivery initiative groups */
                    .di-group{margin-top:10px;}
                    .di-head{display:flex;align-items:center;justify-content:space-between;gap:12px;background:var(--p50);border:1px solid var(--p200);border-radius:6px;padding:8px 12px;font-size:0.86rem;font-weight:700;color:var(--p800);cursor:pointer;}
                    .di-head:hover{background:#EDE4FF;}
                    .di-head.none{background:var(--g100);border-color:var(--g200);color:var(--g600);cursor:default;}
                    .di-count{font-size:0.72rem;font-weight:600;color:var(--g500);white-space:nowrap;}
                    .legend{display:flex;gap:18px;align-items:center;margin-top:20px;padding:12px 16px;background:var(--g100);border-radius:8px;border:1px solid var(--g200);font-size:0.78rem;color:var(--g600);flex-wrap:wrap;}
                    .legend-item{display:flex;align-items:center;gap:6px;}
                    .legend-swatch{width:20px;height:10px;border-radius:3px;}
                    .legend-diamond{width:10px;height:10px;background:#fff;border:2px solid var(--p800);transform:rotate(45deg);}
                    .no-data{padding:24px;color:var(--g500);font-size:0.85rem;}
                    /* detail panel */
                    .dp-overlay{display:none;position:fixed;top:0;left:0;width:100vw;height:100vh;background:rgba(0,0,0,0.3);z-index:150;}
                    .dp-overlay.active{display:block;}
                    .detail-panel{position:fixed;top:0;right:-440px;width:420px;max-width:92vw;height:100vh;background:#fff;box-shadow:-4px 0 20px rgba(0,0,0,0.25);padding:24px;overflow-y:auto;z-index:200;transition:right 0.25s ease;}
                    .detail-panel.active{right:0;}
                    .detail-panel h3{font-size:1.15rem;color:var(--p800);margin-bottom:10px;padding-right:28px;}
                    .dp-close{position:absolute;top:12px;right:12px;background:none;border:none;font-size:1.5rem;cursor:pointer;color:var(--g500);}
                    .dp-back{display:inline-block;margin-bottom:12px;font-size:0.82rem;font-weight:600;color:var(--p600);cursor:pointer;}
                    .dp-back:hover{text-decoration:underline;color:var(--p800);}
                    .dp-kicker{display:inline-block;font-size:0.7rem;text-transform:uppercase;letter-spacing:0.05em;font-weight:700;color:#fff;background:var(--p600);padding:3px 10px;border-radius:12px;margin-bottom:8px;}
                    .dp-kicker.epic{background:var(--p800);}
                    .dp-update-btn{display:inline-block;background:var(--p400);color:#fff;text-decoration:none;padding:9px 16px;border-radius:6px;font-weight:600;font-size:0.85rem;margin-bottom:14px;}
                    .dp-update-btn:hover{background:var(--p600);color:#fff;}
                    .dp-meta{font-size:0.82rem;color:var(--g600);margin-bottom:16px;}
                    .dp-meta dt{font-weight:700;color:var(--g900);margin-top:8px;}
                    .dp-meta dd{margin:2px 0 0 0;line-height:1.45;}
                    .dp-link{color:var(--p600);font-weight:600;cursor:pointer;}
                    .dp-link:hover{text-decoration:underline;}
                    .dp-sub{font-size:0.85rem;color:var(--p800);margin:16px 0 6px 0;}
                    .dp-list{list-style:none;display:flex;flex-direction:column;gap:6px;}
                    .dp-list li{background:var(--p50);border:1px solid var(--p200);border-radius:6px;padding:8px 12px;font-size:0.8rem;color:var(--g900);cursor:pointer;}
                    .dp-list li:hover{background:var(--p200);}
                    .dp-list li.current{background:var(--p800);color:#fff;cursor:default;}
                    .dp-list li .li-meta{display:block;font-size:0.72rem;color:var(--g500);margin-top:2px;}
                    .dp-list li.current .li-meta{color:#DDBDFF;}
                    .dp-plan-link{color:var(--p600);text-decoration:none;font-weight:600;display:block;}
                    .dp-plan-link:hover{text-decoration:underline;}
                    .dp-empty{font-size:0.8rem;color:var(--g500);font-style:italic;}
                    .jira-pill{display:inline-block;background:var(--p50);color:var(--p600);border:1px solid var(--p200);border-radius:10px;padding:1px 8px;font-size:0.68rem;font-weight:700;margin:0 4px 2px 0;white-space:nowrap;}
                    .rag-dot{display:inline-block;width:12px;height:12px;border-radius:50%;vertical-align:middle;margin-right:6px;}
                </style>
            </head>
            <body>
                <div class="roadmap-container">
                    <div class="roadmap-header">
                        <h1>UCL Portfolio Epic Roadmap</h1>
                        <div class="meta">Portfolio Epics: <xsl:value-of select="count($allProjects)"/> &#8226; Delivery Initiatives: <xsl:value-of select="count($allProgrammes)"/></div>
                    </div>
                    <div class="controls">
                        <input type="text" id="nameFilter" class="name-filter" placeholder="Filter by name..." oninput="onNameFilter(this)" autocomplete="off"/>
                        <label class="switch-wrap"><input type="checkbox" id="diSwitch" checked="checked" onchange="onGroupToggle(this)"/><span class="switch"></span><span class="switch-label">Group by Delivery Initiative</span></label>
                        <div><span class="ctl-title">Sort by: </span>
                            <select id="sortBy" onchange="onSortChange(this)">
                                <option value="start">Start date</option>
                                <option value="end">End date</option>
                                <option value="status" selected="selected">Status</option>
                            </select>
                        </div>
                        <span class="filter-count" id="filterCount"></span>
                    </div>
                    <nav class="portfolio-nav" id="portfolioNav"></nav>
                    <div id="portfolioSections"><p>Loading...</p></div>
                    <div class="legend" id="legend"></div>
                </div>
                <div class="dp-overlay" id="dpOverlay" onclick="closeDetail()"></div>
                <div class="detail-panel" id="detailPanel"></div>

                <script type="text/javascript">
                    // ---- Delivery Initiatives (Programmes) ----
                    var PROGRAMMES = [<xsl:for-each select="$allProgrammes">
                        <xsl:sort select="own_slot_value[slot_reference='name']/value"/>
                        <xsl:variable name="prog" select="current()"/>
                        {
                        "id":"<xsl:value-of select="eas:jsonText(string($prog/name))"/>",
                        "name":"<xsl:value-of select="eas:jsonText(string($prog/own_slot_value[slot_reference='name']/value))"/>",
                        "ref":"<xsl:value-of select="eas:jsonText(string($prog/own_slot_value[slot_reference='ea_reference']/value))"/>",
                        "description":"<xsl:value-of select="eas:jsonText(string($prog/own_slot_value[slot_reference='description']/value))"/>",
                        "portfolio":"<xsl:value-of select="eas:jsonText(eas:portfolio($prog))"/>",
                        "status":"<xsl:value-of select="eas:jsonText(eas:statusLabel($prog))"/>",
                        "classification":"<xsl:value-of select="eas:jsonText(eas:pmValue($prog,'Change Classification'))"/>",
                        "rag":"<xsl:value-of select="eas:jsonText(eas:pmValue($prog,'RAG'))"/>",
                        "updateUrl":"<xsl:value-of select="eas:jsonText(eas:updateUrl($prog))"/>",
                        "jira":[<xsl:for-each select="eas:pmValues($prog,'Jira Component')[normalize-space(.)!='']">"<xsl:value-of select="eas:jsonText(.)"/>"<xsl:if test="not(position()=last())">,</xsl:if></xsl:for-each>],
                        "strategicPlans":[<xsl:for-each select="$allStrategicPlans[name = $prog/own_slot_value[slot_reference='ca_strategic_plans_supported']/value]"><xsl:sort select="own_slot_value[slot_reference='name']/value"/>{"id":"<xsl:value-of select="eas:jsonText(string(current()/name))"/>","name":"<xsl:value-of select="eas:jsonText(string(current()/own_slot_value[slot_reference='name']/value))"/>"}<xsl:if test="not(position()=last())">,</xsl:if></xsl:for-each>],
                        "roadmaps":[<xsl:for-each select="$allRoadmaps[name = $prog/own_slot_value[slot_reference='contained_in_roadmap']/value]"><xsl:sort select="own_slot_value[slot_reference='name']/value"/>"<xsl:value-of select="eas:jsonText(string(current()/own_slot_value[slot_reference='name']/value))"/>"<xsl:if test="not(position()=last())">,</xsl:if></xsl:for-each>],
                        "discoveryStart":"<xsl:value-of select="$prog/own_slot_value[slot_reference='Discovery Planned Start']/value"/>",
                        "discoveryEnd":"<xsl:value-of select="$prog/own_slot_value[slot_reference='Discovery Due Date']/value"/>",
                        "elaborationStart":"<xsl:value-of select="$prog/own_slot_value[slot_reference='Elaboration Planned Start']/value"/>",
                        "elaborationEnd":"<xsl:value-of select="$prog/own_slot_value[slot_reference='Elaboration Planned Due']/value"/>",
                        "deliveryStart":"<xsl:value-of select="$prog/own_slot_value[slot_reference='Delivery Planned Start']/value"/>",
                        "deliveryEnd":"<xsl:value-of select="$prog/own_slot_value[slot_reference='Delivery Due Date']/value"/>"
                        }<xsl:if test="not(position()=last())">,</xsl:if>
                    </xsl:for-each>];

                    // ---- Portfolio Epics (Projects) ----
                    // Parent initiative: the project's contained_in_programme, or a programme listing it in projects_for_programme.
                    // Portfolio: the epic's own 'Lead Portfolio' stakeholder, then its initiative's portfolio,
                    // then any "(Portfolio)" stakeholder group, so epics with no initiative still land in their portfolio.
                    var PROJECTS = [<xsl:for-each select="$allProjects">
                        <xsl:sort select="own_slot_value[slot_reference='name']/value"/>
                        <xsl:variable name="pj" select="current()"/>
                        <xsl:variable name="parent" select="($allProgrammes[name = $pj/own_slot_value[slot_reference='contained_in_programme']/value] | $allProgrammes[own_slot_value[slot_reference='projects_for_programme']/value = $pj/name])[1]"/>
                        <xsl:variable name="ownPortfolio" select="eas:portfolio($pj)"/>
                        {
                        "id":"<xsl:value-of select="eas:jsonText(string($pj/name))"/>",
                        "name":"<xsl:value-of select="eas:jsonText(string($pj/own_slot_value[slot_reference='name']/value))"/>",
                        "ref":"<xsl:value-of select="eas:jsonText(string($pj/own_slot_value[slot_reference='ea_reference']/value))"/>",
                        "description":"<xsl:value-of select="eas:jsonText(string($pj/own_slot_value[slot_reference='description']/value))"/>",
                        "start":"<xsl:value-of select="eas:jsonText(string($pj/own_slot_value[slot_reference='ca_proposed_start_date_iso_8601']/value[1]))"/>",
                        "due":"<xsl:value-of select="eas:jsonText(string($pj/own_slot_value[slot_reference='ca_forecast_end_date_iso_8601']/value[1]))"/>",
                        "status":"<xsl:value-of select="eas:jsonText(eas:statusLabel($pj))"/>",
                        "classification":"<xsl:value-of select="eas:jsonText(eas:pmValue($pj,'Change Classification'))"/>",
                        "rag":"<xsl:value-of select="eas:jsonText(eas:pmValue($pj,'RAG'))"/>",
                        "updateUrl":"<xsl:value-of select="eas:jsonText(eas:updateUrl($pj))"/>",
                        "jira":[<xsl:for-each select="eas:pmValues($pj,'Jira Component')[normalize-space(.)!='']">"<xsl:value-of select="eas:jsonText(.)"/>"<xsl:if test="not(position()=last())">,</xsl:if></xsl:for-each>],
                        "strategicPlans":[<xsl:for-each select="$allStrategicPlans[name = $pj/own_slot_value[slot_reference='ca_strategic_plans_supported']/value]"><xsl:sort select="own_slot_value[slot_reference='name']/value"/>{"id":"<xsl:value-of select="eas:jsonText(string(current()/name))"/>","name":"<xsl:value-of select="eas:jsonText(string(current()/own_slot_value[slot_reference='name']/value))"/>"}<xsl:if test="not(position()=last())">,</xsl:if></xsl:for-each>],
                        "programmeId":"<xsl:value-of select="eas:jsonText(string($parent/name))"/>",
                        <xsl:variable name="parentPortfolio" select="if ($parent) then string(eas:portfolio($parent)) else ''"/>
                        "portfolio":"<xsl:value-of select="eas:jsonText(if (normalize-space($ownPortfolio) != '') then $ownPortfolio else if (normalize-space($parentPortfolio) != '') then $parentPortfolio else string(eas:stakeholderPortfolio($pj)))"/>"
                        }<xsl:if test="not(position()=last())">,</xsl:if>
                    </xsl:for-each>];

                    var NO_PORTFOLIO='(no portfolio)';
                    var NO_INITIATIVE='No Delivery Initiative';

                    // ---- Indexes ----
                    var PROG_BY_ID={}, PROJ_BY_ID={};
                    PROGRAMMES.forEach(function(p){ p.epicIds=[]; PROG_BY_ID[p.id]=p; });
                    PROJECTS.forEach(function(pj){
                        PROJ_BY_ID[pj.id]=pj;
                        var parent=PROG_BY_ID[pj.programmeId];
                        if(parent){ parent.epicIds.push(pj.id); } else { pj.programmeId=''; }
                    });

                    // ---- Helpers ----
                    function esc(s){ if(s===null||s===undefined) return ''; return String(s).replace(/&amp;/g,'&amp;amp;').replace(/&lt;/g,'&amp;lt;').replace(/&gt;/g,'&amp;gt;').replace(/"/g,'&amp;quot;'); }
                    function ragClass(v){ if(!v) return ''; var s=v.toLowerCase(); if(s.indexOf('red')!==-1) return 'rag-red'; if(s.indexOf('amber')!==-1||s.indexOf('yellow')!==-1) return 'rag-amber'; if(s.indexOf('green')!==-1) return 'rag-green'; return ''; }
                    function ragDot(v){ var c=ragClass(v); return c?'&lt;span class="rag-dot '+c+'"&gt;&lt;/span&gt;':''; }
                    function jiraPills(list){ return (list||[]).map(function(j){ return '&lt;span class="jira-pill"&gt;'+esc(j)+'&lt;/span&gt;'; }).join(''); }

                    // ---- Date maths (chart window 1 Aug 2026 to 31 Jul 2028) ----
                    var CHART_START=Date.UTC(2026,7,1), CHART_END=Date.UTC(2028,6,31);
                    var CHART_DAYS=(CHART_END-CHART_START)/86400000;
                    function parseD(s){ if(!s) return null; var m=/^(\d{4})-(\d{2})-(\d{2})/.exec(s); if(!m) return null; return Date.UTC(+m[1],+m[2]-1,+m[3]); }
                    function pctOf(d){ var p=((d-CHART_START)/86400000)/CHART_DAYS*100; return Math.max(0,Math.min(100,p)); }
                    function fmtD(s){ var d=parseD(s); if(d===null) return 'TBC'; var mo=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec']; var dt=new Date(d); return dt.getUTCDate()+' '+mo[dt.getUTCMonth()]+' '+dt.getUTCFullYear(); }

                    // ---- Status colours: known stages get fixed colours, others take the next spare colour ----
                    var STATUS_PALETTE=['#0EA5E9','#E11D48','#CA8A04','#0D9488','#DB2777','#64748B'];
                    function knownStatus(s){
                        var n=String(s||'').replace(/^\s*\d+\.\s*/,'').trim().toLowerCase();
                        if(!n) return null;
                        if(n.indexOf('backlog')!==-1||n.indexOf('not started')!==-1||n.indexOf('to do')!==-1) return [0,'#8E9BAE'];
                        if(n.indexOf('idea')!==-1||n.indexOf('proposed')!==-1) return [1,'#993AFF'];
                        if(n.indexOf('discover')!==-1) return [2,'#2AA198'];
                        if(n.indexOf('elaborat')!==-1||n.indexOf('governance')!==-1||n.indexOf('design')!==-1) return [3,'#7B2DF8'];
                        if(n.indexOf('progress')!==-1||n.indexOf('deliver')!==-1||n.indexOf('active')!==-1) return [4,'#1AAB40'];
                        if(n.indexOf('hold')!==-1||n.indexOf('block')!==-1) return [5,'#F59E0B'];
                        if(n.indexOf('done')!==-1||n.indexOf('complete')!==-1||n.indexOf('closed')!==-1) return [6,'#2E7D32'];
                        return null;
                    }
                    var STATUS_LIST=[], STATUS_INFO={};
                    (function buildStatuses(){
                        var names=[];
                        PROJECTS.forEach(function(p){ var s=(p.status||'').trim(); if(s &amp;&amp; names.indexOf(s)===-1) names.push(s); });
                        names.sort(function(a,b){ var ka=knownStatus(a), kb=knownStatus(b); return ((ka?ka[0]:50)-(kb?kb[0]:50)) || a.localeCompare(b); });
                        var extra=0;
                        names.forEach(function(n,i){
                            var k=knownStatus(n);
                            STATUS_INFO[n]={rank:i, colour:(k?k[1]:STATUS_PALETTE[extra++ % STATUS_PALETTE.length])};
                            STATUS_LIST.push(n);
                        });
                    })();
                    function statusColour(s){ var i=STATUS_INFO[(s||'').trim()]; return i?i.colour:'#9CA3AF'; }
                    function statusRank(s){ var i=STATUS_INFO[(s||'').trim()]; return i?i.rank:999; }
                    function statusPill(s){ return s ? '&lt;span class="status-pill" style="background:'+statusColour(s)+';"&gt;'+esc(s)+'&lt;/span&gt;' : ''; }

                    // ---- View state ----
                    // Opens grouped by delivery initiative, sorted by status
                    var groupByInitiative=true, sortMode='status', activeTab=null;

                    // ---- Free-text filter: matches the epic's name or reference, or its delivery initiative's name ----
                    var nameFilter='';
                    function onNameFilter(inp){ nameFilter=String(inp.value||'').trim().toLowerCase(); buildTabs(); }
                    function matchesFilter(pj){
                        if(!nameFilter) return true;
                        var parent=PROG_BY_ID[pj.programmeId];
                        var hay=[pj.name, pj.ref, parent?parent.name:''].join(' ').toLowerCase();
                        return hay.indexOf(nameFilter)!==-1;
                    }
                    function visibleEpics(){ return PROJECTS.filter(matchesFilter); }
                    // Default sort: start date when ungrouped, status inside delivery initiative sections.
                    // Once the user picks a sort themselves, their choice is kept when grouping is switched.
                    var userPickedSort=false;
                    function onGroupToggle(cb){
                        groupByInitiative=cb.checked;
                        if(!userPickedSort){
                            sortMode=groupByInitiative?'status':'start';
                            var sel=document.getElementById('sortBy');
                            if(sel) sel.value=sortMode;
                        }
                        buildTabs();
                    }
                    function onSortChange(sel){ sortMode=sel.value; userPickedSort=true; buildTabs(); }

                    // ---- Sorting: epics with no value for the chosen field go last; ties break on start date then name ----
                    function dateKey(s){ var d=parseD(s); return d===null?Infinity:d; }
                    function byName(a,b){ return (a.name||'').localeCompare(b.name||''); }
                    function epicComparator(a,b){
                        var d=0;
                        if(sortMode==='end') d=dateKey(a.due)-dateKey(b.due);
                        else if(sortMode==='status') d=statusRank(a.status)-statusRank(b.status);
                        else d=dateKey(a.start)-dateKey(b.start);
                        if(isNaN(d)) d=0;
                        if(d) return d;
                        var s=dateKey(a.start)-dateKey(b.start);
                        if(!isNaN(s) &amp;&amp; s) return s;
                        return byName(a,b);
                    }

                    // ---- Timeline rows ----
                    function gridLines(){ var h=''; for(var i=0;i&lt;8;i++) h+='&lt;div class="grid-line"&gt;&lt;/div&gt;'; return '&lt;div class="grid-lines"&gt;'+h+'&lt;/div&gt;'; }
                    function termHeader(){
                        var terms=['T1 26/27','T2 26/27','T3 26/27','T4 26/27','T1 27/28','T2 27/28','T3 27/28','T4 27/28'];
                        return '&lt;div class="term-header"&gt;&lt;div class="label-col"&gt;Portfolio Epic&lt;/div&gt;'+terms.map(function(t){ return '&lt;div class="term-cell"&gt;'+t+'&lt;/div&gt;'; }).join('')+'&lt;/div&gt;';
                    }
                    function epicTimeline(pj){
                        var s=parseD(pj.start), e=parseD(pj.due), html=gridLines();
                        if(s===null &amp;&amp; e===null) return html+'&lt;span class="no-dates"&gt;No dates set&lt;/span&gt;';
                        var tip=esc(pj.name)+': '+fmtD(pj.start)+' \u2013 '+fmtD(pj.due)+(pj.status?' ('+esc(pj.status)+')':'');
                        if(s!==null &amp;&amp; e!==null &amp;&amp; e&gt;=CHART_START &amp;&amp; s&lt;=CHART_END){
                            var left=pctOf(s), right=pctOf(e), width=Math.max(right-left,0.6);
                            html+='&lt;div class="epic-bar" style="left:'+left.toFixed(2)+'%;width:'+width.toFixed(2)+'%;background:'+statusColour(pj.status)+';" title="'+tip+'"&gt;&lt;/div&gt;';
                            if(s&lt;CHART_START) html+='&lt;div class="pre-start"&gt;&lt;span class="pre-start-badge"&gt;pre 26/27&lt;/span&gt;&lt;/div&gt;';
                        }
                        if(e!==null &amp;&amp; e&gt;=CHART_START &amp;&amp; e&lt;=CHART_END){
                            html+='&lt;div class="due-marker" style="left:'+pctOf(e).toFixed(2)+'%;" title="Due '+fmtD(pj.due)+'"&gt;&lt;/div&gt;';
                        }
                        if((e!==null &amp;&amp; e&lt;CHART_START) || (s!==null &amp;&amp; s&gt;CHART_END)) html+='&lt;span class="no-dates"&gt;Outside the chart window ('+fmtD(pj.start)+' \u2013 '+fmtD(pj.due)+')&lt;/span&gt;';
                        else if(s===null) html+='&lt;span class="no-dates" style="left:auto;right:8px;"&gt;No start date&lt;/span&gt;';
                        return html;
                    }
                    function epicRow(pj){
                        var rag=ragClass(pj.rag);
                        // When not grouped, show the delivery initiative under the epic name as a link to its details
                        var parent=PROG_BY_ID[pj.programmeId];
                        var diLink=(parent &amp;&amp; !groupByInitiative)
                            ? '&lt;span class="epic-di" onclick="event.stopPropagation(); openProgramme(\''+parent.id+'\', true)" title="Open this Delivery Initiative"&gt;&#8627; '+esc(parent.name)+'&lt;/span&gt;'
                            : '';
                        return '&lt;div class="epic-row" onclick="openProject(\''+pj.id+'\', true)"&gt;'
                            +'&lt;div class="epic-label"&gt;'+(rag?'&lt;span class="rag '+rag+'"&gt;&lt;/span&gt;':'')
                            +'&lt;span class="epic-ref"&gt;'+esc(pj.ref)+'&lt;/span&gt;&lt;span class="epic-name"&gt;'+esc(pj.name)+diLink+'&lt;/span&gt;'+statusPill(pj.status)+'&lt;/div&gt;'
                            +'&lt;div class="timeline-area"&gt;'+epicTimeline(pj)+'&lt;/div&gt;&lt;/div&gt;';
                    }

                    // ---- Tabs: one per portfolio, "(no portfolio)" last ----
                    function portfolioOf(pj){ return pj.portfolio || NO_PORTFOLIO; }
                    function sid(name){ return name.replace(/[^A-Za-z0-9]/g,'-'); }
                    function renderSection(name){
                        var list=visibleEpics().filter(function(pj){ return portfolioOf(pj)===name; }).sort(epicComparator);
                        var html=termHeader();
                        if(!groupByInitiative) return html+list.map(epicRow).join('');
                        // Group by delivery initiative; epics with none go at the bottom
                        var groups={}, order=[], none=[];
                        list.forEach(function(pj){
                            if(!pj.programmeId){ none.push(pj); return; }
                            if(!groups[pj.programmeId]){ groups[pj.programmeId]=[]; order.push(pj.programmeId); }
                            groups[pj.programmeId].push(pj);
                        });
                        order.sort(function(a,b){ return byName(PROG_BY_ID[a],PROG_BY_ID[b]); });
                        order.forEach(function(pid){
                            var p=PROG_BY_ID[pid], n=groups[pid].length;
                            html+='&lt;div class="di-group"&gt;&lt;div class="di-head" onclick="openProgramme(\''+pid+'\', true)" title="Open this Delivery Initiative"&gt;'
                                +'&lt;span&gt;'+(p.ref?esc(p.ref)+' &#8212; ':'')+esc(p.name)+'&lt;/span&gt;&lt;span class="di-count"&gt;'+n+(n===1?' epic':' epics')+'&lt;/span&gt;&lt;/div&gt;'
                                +groups[pid].map(epicRow).join('')+'&lt;/div&gt;';
                        });
                        if(none.length){
                            html+='&lt;div class="di-group"&gt;&lt;div class="di-head none"&gt;&lt;span&gt;'+NO_INITIATIVE+'&lt;/span&gt;&lt;span class="di-count"&gt;'+none.length+(none.length===1?' epic':' epics')+'&lt;/span&gt;&lt;/div&gt;'
                                +none.map(epicRow).join('')+'&lt;/div&gt;';
                        }
                        return html;
                    }
                    function buildTabs(){
                        var names=[], counts={};
                        var shown=visibleEpics();
                        shown.forEach(function(pj){ var k=portfolioOf(pj); if(!counts[k]){ counts[k]=0; names.push(k); } counts[k]++; });
                        var fc=document.getElementById('filterCount');
                        if(fc) fc.textContent = nameFilter ? (shown.length+' of '+PROJECTS.length+' epics match') : '';
                        names.sort(function(a,b){ if((a===NO_PORTFOLIO)!==(b===NO_PORTFOLIO)) return a===NO_PORTFOLIO?1:-1; return a.localeCompare(b); });
                        var ids=names.map(sid);
                        if(!activeTab || ids.indexOf(activeTab)===-1) activeTab=ids[0]||null;
                        var nav='', secs='';
                        names.forEach(function(name,i){
                            var on=(ids[i]===activeTab);
                            nav+='&lt;a id="pf-nav-'+ids[i]+'" class="'+(on?'active':'')+'" onclick="showTab(\''+ids[i]+'\')"&gt;'+esc(name)+'&lt;span class="tab-count"&gt;('+counts[name]+')&lt;/span&gt;&lt;/a&gt;';
                            secs+='&lt;div class="portfolio-section" id="pf-section-'+ids[i]+'" style="display:'+(on?'block':'none')+';"&gt;'+renderSection(name)+'&lt;/div&gt;';
                        });
                        document.getElementById('portfolioNav').innerHTML=nav;
                        document.getElementById('portfolioSections').innerHTML=secs||('&lt;div class="no-data"&gt;'+(nameFilter?'No portfolio epics match &#8220;'+esc(nameFilter)+'&#8221;.':'No portfolio epics found.')+'&lt;/div&gt;');
                    }
                    function showTab(id){
                        activeTab=id;
                        var secs=document.querySelectorAll('#portfolioSections .portfolio-section');
                        for(var i=0;i&lt;secs.length;i++) secs[i].style.display=(secs[i].id==='pf-section-'+id)?'block':'none';
                        var navs=document.querySelectorAll('#portfolioNav a');
                        for(var j=0;j&lt;navs.length;j++) navs[j].classList.toggle('active', navs[j].id==='pf-nav-'+id);
                    }
                    function renderLegend(){
                        var html='&lt;span style="font-weight:600;color:var(--g900);"&gt;Status:&lt;/span&gt;';
                        STATUS_LIST.forEach(function(s){ html+='&lt;div class="legend-item"&gt;&lt;div class="legend-swatch" style="background:'+statusColour(s)+';"&gt;&lt;/div&gt; '+esc(s)+'&lt;/div&gt;'; });
                        html+='&lt;div class="legend-item"&gt;&lt;div class="legend-swatch" style="background:#9CA3AF;"&gt;&lt;/div&gt; No status&lt;/div&gt;';
                        html+='&lt;span style="margin-left:16px;font-weight:600;color:var(--g900);"&gt;Epic Due:&lt;/span&gt;&lt;div class="legend-item"&gt;&lt;div class="legend-diamond"&gt;&lt;/div&gt; Due date&lt;/div&gt;';
                        document.getElementById('legend').innerHTML=html;
                    }

                    // ---- Details pane with drill-down history ----
                    var HISTORY=[];
                    function detailRow(label,val){ if(!val) return ''; return '&lt;dt&gt;'+esc(label)+'&lt;/dt&gt;&lt;dd&gt;'+esc(val)+'&lt;/dd&gt;'; }
                    function phaseRow(label,s,e){ if(!s &amp;&amp; !e) return ''; return '&lt;dt&gt;'+esc(label)+'&lt;/dt&gt;&lt;dd&gt;'+fmtD(s)+' \u2013 '+fmtD(e)+'&lt;/dd&gt;'; }
                    function strategicPlanUrl(id){
                        return 'report?XML=reportXML.xml&amp;PMA='+encodeURIComponent(id)
                            +'&amp;cl=en-gb&amp;XSL='+encodeURIComponent('user/ucl_strategic_plan_summary.xsl')
                            +'&amp;PAGEXSL=&amp;LABEL='+encodeURIComponent('Strategic Plan Summary -'+id+'Link')
                            +'&amp;essscope='+encodeURIComponent('W10%3D');
                    }
                    function plansSection(plans){
                        var html='&lt;h4 class="dp-sub"&gt;Strategic Plans Supported&lt;/h4&gt;';
                        if(!plans || !plans.length) return html+'&lt;p class="dp-empty"&gt;No strategic plans linked.&lt;/p&gt;';
                        return html+'&lt;ul class="dp-list"&gt;'+plans.map(function(sp){ return '&lt;li&gt;&lt;a class="dp-plan-link" href="'+strategicPlanUrl(sp.id)+'" target="_blank" rel="noopener"&gt;'+esc(sp.name)+'&lt;/a&gt;&lt;/li&gt;'; }).join('')+'&lt;/ul&gt;';
                    }
                    function epicListItem(pj, currentId){
                        var meta=[fmtD(pj.start)+' \u2013 '+fmtD(pj.due)]; if(pj.status) meta.push(pj.status);
                        var cur=(pj.id===currentId);
                        return '&lt;li class="'+(cur?'current':'')+'"'+(cur?'':' onclick="openProject(\''+pj.id+'\')"')+'&gt;&lt;strong&gt;'+esc(pj.name)+'&lt;/strong&gt;&lt;span class="li-meta"&gt;'+esc(meta.join(' \u2022 '))+'&lt;/span&gt;&lt;/li&gt;';
                    }
                    function backLink(){
                        if(HISTORY.length &lt; 2) return '';
                        var prev=HISTORY[HISTORY.length-2];
                        var item=(prev.type==='project')?PROJ_BY_ID[prev.id]:PROG_BY_ID[prev.id];
                        return item ? '&lt;a class="dp-back" onclick="goBack()"&gt;&#8592; Back to '+esc(item.name)+'&lt;/a&gt;' : '';
                    }
                    function pushHistory(type,id,fresh){
                        if(fresh) HISTORY=[];
                        var last=HISTORY[HISTORY.length-1];
                        if(!last || last.type!==type || last.id!==id) HISTORY.push({type:type,id:id});
                    }
                    function goBack(){
                        HISTORY.pop();
                        var prev=HISTORY.pop();
                        if(!prev) return;
                        if(prev.type==='project') openProject(prev.id); else openProgramme(prev.id);
                    }

                    // fresh=true when opened from the roadmap itself, which starts a new navigation trail
                    function openProject(id, fresh){
                        var pj=PROJ_BY_ID[id]; if(!pj) return;
                        pushHistory('project',id,fresh);
                        var parent=PROG_BY_ID[pj.programmeId];
                        var html='&lt;button class="dp-close" onclick="closeDetail()"&gt;&#215;&lt;/button&gt;'+backLink();
                        html+='&lt;div class="dp-kicker epic"&gt;Portfolio Epic&lt;/div&gt;&lt;h3&gt;'+esc(pj.name)+'&lt;/h3&gt;';
                        if(pj.updateUrl) html+='&lt;a class="dp-update-btn" href="'+esc(pj.updateUrl)+'" target="_blank" rel="noopener"&gt;&#9998; Update Portfolio Epic&lt;/a&gt;';
                        html+='&lt;dl class="dp-meta"&gt;';
                        html+=detailRow('Reference', pj.ref);
                        html+=detailRow('Portfolio', pj.portfolio);
                        if(pj.status) html+='&lt;dt&gt;Status&lt;/dt&gt;&lt;dd&gt;'+statusPill(pj.status)+'&lt;/dd&gt;';
                        html+=detailRow('Change Classification', pj.classification);
                        if(pj.rag) html+='&lt;dt&gt;RAG&lt;/dt&gt;&lt;dd&gt;'+ragDot(pj.rag)+esc(pj.rag)+'&lt;/dd&gt;';
                        if(pj.jira &amp;&amp; pj.jira.length) html+='&lt;dt&gt;Jira Component&lt;/dt&gt;&lt;dd&gt;'+jiraPills(pj.jira)+'&lt;/dd&gt;';
                        html+='&lt;dt&gt;Start Date&lt;/dt&gt;&lt;dd&gt;'+fmtD(pj.start)+'&lt;/dd&gt;&lt;dt&gt;Due Date&lt;/dt&gt;&lt;dd&gt;'+fmtD(pj.due)+'&lt;/dd&gt;';
                        html+='&lt;dt&gt;Parent Delivery Initiative&lt;/dt&gt;&lt;dd&gt;'+(parent?'&lt;span class="dp-link" onclick="openProgramme(\''+parent.id+'\')"&gt;'+esc(parent.name)+'&lt;/span&gt;':'&lt;span class="dp-empty"&gt;None&lt;/span&gt;')+'&lt;/dd&gt;';
                        html+=detailRow('Description', pj.description);
                        html+='&lt;/dl&gt;';
                        if(parent){
                            var sibs=parent.epicIds.map(function(x){ return PROJ_BY_ID[x]; }).filter(Boolean).sort(epicComparator);
                            html+='&lt;h4 class="dp-sub"&gt;Epics in this Delivery Initiative ('+sibs.length+')&lt;/h4&gt;&lt;ul class="dp-list"&gt;'+sibs.map(function(s){ return epicListItem(s,pj.id); }).join('')+'&lt;/ul&gt;';
                        }
                        html+=plansSection(pj.strategicPlans);
                        showDetail(html);
                    }
                    function openProgramme(id, fresh){
                        var p=PROG_BY_ID[id]; if(!p) return;
                        pushHistory('programme',id,fresh);
                        var html='&lt;button class="dp-close" onclick="closeDetail()"&gt;&#215;&lt;/button&gt;'+backLink();
                        html+='&lt;div class="dp-kicker"&gt;Delivery Initiative&lt;/div&gt;&lt;h3&gt;'+esc(p.name)+'&lt;/h3&gt;';
                        if(p.updateUrl) html+='&lt;a class="dp-update-btn" href="'+esc(p.updateUrl)+'" target="_blank" rel="noopener"&gt;&#9998; update this Initiative&lt;/a&gt;';
                        html+='&lt;dl class="dp-meta"&gt;';
                        html+=detailRow('Reference', p.ref);
                        html+=detailRow('Portfolio', p.portfolio);
                        html+=detailRow('Status', p.status);
                        html+=detailRow('Change Classification', p.classification);
                        if(p.rag) html+='&lt;dt&gt;RAG&lt;/dt&gt;&lt;dd&gt;'+ragDot(p.rag)+esc(p.rag)+'&lt;/dd&gt;';
                        if(p.jira &amp;&amp; p.jira.length) html+='&lt;dt&gt;Jira Component&lt;/dt&gt;&lt;dd&gt;'+jiraPills(p.jira)+'&lt;/dd&gt;';
                        if(p.roadmaps &amp;&amp; p.roadmaps.length) html+=detailRow(p.roadmaps.length===1?'Roadmap':'Roadmaps', p.roadmaps.join(', '));
                        html+=detailRow('Description', p.description);
                        html+=phaseRow('Discovery', p.discoveryStart, p.discoveryEnd);
                        html+=phaseRow('Elaboration', p.elaborationStart, p.elaborationEnd);
                        html+=phaseRow('Delivery', p.deliveryStart, p.deliveryEnd);
                        html+='&lt;/dl&gt;';
                        var epics=p.epicIds.map(function(x){ return PROJ_BY_ID[x]; }).filter(Boolean).sort(epicComparator);
                        html+='&lt;h4 class="dp-sub"&gt;Portfolio Epics ('+epics.length+')&lt;/h4&gt;';
                        html+=epics.length ? '&lt;ul class="dp-list"&gt;'+epics.map(function(s){ return epicListItem(s,null); }).join('')+'&lt;/ul&gt;' : '&lt;p class="dp-empty"&gt;No portfolio epics linked.&lt;/p&gt;';
                        html+=plansSection(p.strategicPlans);
                        showDetail(html);
                    }
                    function showDetail(html){
                        var dp=document.getElementById('detailPanel');
                        dp.innerHTML=html; dp.scrollTop=0; dp.classList.add('active');
                        document.getElementById('dpOverlay').classList.add('active');
                    }
                    function closeDetail(){
                        HISTORY=[];
                        document.getElementById('detailPanel').classList.remove('active');
                        document.getElementById('dpOverlay').classList.remove('active');
                    }

                    document.addEventListener('DOMContentLoaded', function(){
                        console.log('Portfolio epics:', PROJECTS);
                        // Browsers can restore form values on refresh, so read the controls rather than assume the defaults
                        var sw=document.getElementById('diSwitch'), sb=document.getElementById('sortBy'), nf=document.getElementById('nameFilter');
                        if(sw) groupByInitiative=!!sw.checked;
                        if(sb &amp;&amp; sb.value) sortMode=sb.value;
                        if(nf) nameFilter=String(nf.value||'').trim().toLowerCase();
                        renderLegend();
                        buildTabs();
                    });
                    document.addEventListener('keydown', function(e){ if(e.key==='Escape') closeDetail(); });
                </script>
            </body>
        </html>
    </xsl:template>
</xsl:stylesheet>
