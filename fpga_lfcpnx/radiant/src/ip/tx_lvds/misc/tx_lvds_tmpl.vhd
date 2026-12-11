component tx_lvds is
    port(
        rdy_o: out std_logic;
        rst_n_i: in std_logic;
        sync_clk_i: in std_logic;
        eclk_i: in std_logic;
        pix_data0_i: in std_logic_vector(23 downto 0);
        pix_data1_i: in std_logic_vector(23 downto 0);
        de_i: in std_logic;
        hsync_i: in std_logic;
        vsync_i: in std_logic;
        clk_ch0_p_o: out std_logic;
        d0_ch0_p_o: out std_logic;
        d1_ch0_p_o: out std_logic;
        d2_ch0_p_o: out std_logic;
        d3_ch0_p_o: out std_logic;
        clk_ch1_p_o: out std_logic;
        d0_ch1_p_o: out std_logic;
        d1_ch1_p_o: out std_logic;
        d2_ch1_p_o: out std_logic;
        d3_ch1_p_o: out std_logic;
        pix_clk_o: out std_logic
    );
end component;

__: tx_lvds port map(
    rdy_o=>,
    rst_n_i=>,
    sync_clk_i=>,
    eclk_i=>,
    pix_data0_i=>,
    pix_data1_i=>,
    de_i=>,
    hsync_i=>,
    vsync_i=>,
    clk_ch0_p_o=>,
    d0_ch0_p_o=>,
    d1_ch0_p_o=>,
    d2_ch0_p_o=>,
    d3_ch0_p_o=>,
    clk_ch1_p_o=>,
    d0_ch1_p_o=>,
    d1_ch1_p_o=>,
    d2_ch1_p_o=>,
    d3_ch1_p_o=>,
    pix_clk_o=>
);
